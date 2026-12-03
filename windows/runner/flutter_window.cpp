#include "flutter_window.h"

#include <dwmapi.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

// The window that receives the WinEvent callbacks (the runner has one).
FlutterWindow* g_occlusion_window = nullptr;

// Visible bounds without the invisible resize border.
bool FrameBounds(HWND hwnd, RECT* rect) {
  return SUCCEEDED(DwmGetWindowAttribute(hwnd, DWMWA_EXTENDED_FRAME_BOUNDS,
                                         rect, sizeof(*rect)));
}

bool IsCloaked(HWND hwnd) {
  DWORD cloaked = 0;
  return SUCCEEDED(DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, &cloaked,
                                         sizeof(cloaked))) &&
         cloaked != 0;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  single_instance_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "de.linefm.app/single_instance",
          &flutter::StandardMethodCodec::GetInstance());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // The window is created cloaked (Win32Window::Create). On the first frame it
  // is shown but stays cloaked: the frame callback fires before the Flutter
  // surface reaches the screen, which showed an empty window for ~200 ms.
  // Dart reports when the loader has really been presented
  // (de.linefm.app/window_reveal, lib/platform/desktop/window_reveal.dart);
  // a timer reveals the window anyway if that signal never comes.
  window_reveal_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "de.linefm.app/window_reveal",
          &flutter::StandardMethodCodec::GetInstance());
  window_reveal_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "reveal") {
          // Two compositor passes so the last rasterised frame is on screen.
          DwmFlush();
          DwmFlush();
          Reveal();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
  // Fully covered window: Dart stops its animations (window_occlusion.dart).
  // Windows sends no occlusion message, so the runner checks on the events
  // that change it: another window comes to the front, is moved, resized,
  // minimized or restored, or this window is cloaked (other virtual desktop).
  // Out-of-context hooks run on this thread's message loop, no polling.
  window_occlusion_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "de.linefm.app/window_occlusion",
          &flutter::StandardMethodCodec::GetInstance());
  g_occlusion_window = this;
  system_events_hook_ = SetWinEventHook(
      EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_MINIMIZEEND, nullptr,
      &FlutterWindow::OnWinEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  cloak_events_hook_ = SetWinEventHook(
      EVENT_OBJECT_CLOAKED, EVENT_OBJECT_UNCLOAKED, nullptr,
      &FlutterWindow::OnWinEvent, GetCurrentProcessId(), 0,
      WINEVENT_OUTOFCONTEXT);

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
    SetTimer(GetHandle(), kRevealTimerId, kRevealFallbackMs, nullptr);
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (system_events_hook_) {
    UnhookWinEvent(system_events_hook_);
    system_events_hook_ = nullptr;
  }
  if (cloak_events_hook_) {
    UnhookWinEvent(cloak_events_hook_);
    cloak_events_hook_ = nullptr;
  }
  if (g_occlusion_window == this) {
    g_occlusion_window = nullptr;
  }
  window_occlusion_channel_ = nullptr;
  single_instance_channel_ = nullptr;
  window_reveal_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_COPYDATA: {
      // Second program start: show the window, hand the arguments to Dart.
      const auto* data = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
      if (data != nullptr && data->dwData == kSingleInstanceCopyData) {
        Reveal();
        ::ShowWindow(hwnd, ::IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
        ::SetForegroundWindow(hwnd);
        if (single_instance_channel_) {
          flutter::EncodableList arguments;
          if (data->lpData != nullptr && data->cbData > 0) {
            const std::string payload(static_cast<const char*>(data->lpData),
                                      data->cbData);
            size_t start = 0;
            while (start < payload.size()) {
              size_t end = payload.find('\n', start);
              if (end == std::string::npos) {
                end = payload.size();
              }
              if (end > start) {
                arguments.emplace_back(payload.substr(start, end - start));
              }
              start = end + 1;
            }
          }
          single_instance_channel_->InvokeMethod(
              "secondInstance",
              std::make_unique<flutter::EncodableValue>(std::move(arguments)));
        }
        return TRUE;
      }
      break;
    }
    case WM_TIMER:
      if (wparam == kRevealTimerId) {
        KillTimer(hwnd, kRevealTimerId);
        Reveal();
        return 0;
      }
      break;
    case WM_WINDOWPOSCHANGED:
      UpdateOcclusion();
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

void CALLBACK FlutterWindow::OnWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd,
                                        LONG id_object, LONG, DWORD, DWORD) {
  // Only whole windows matter, not carets, cursors or controls.
  if (g_occlusion_window == nullptr || id_object != OBJID_WINDOW) {
    return;
  }
  switch (event) {
    case EVENT_SYSTEM_FOREGROUND:
    case EVENT_SYSTEM_MOVESIZEEND:
    case EVENT_SYSTEM_MINIMIZESTART:
    case EVENT_SYSTEM_MINIMIZEEND:
      break;
    case EVENT_OBJECT_CLOAKED:
    case EVENT_OBJECT_UNCLOAKED:
      if (hwnd != g_occlusion_window->GetHandle()) {
        return;
      }
      break;
    default:
      return;
  }
  g_occlusion_window->UpdateOcclusion();
}

bool FlutterWindow::IsFullyCovered() {
  HWND self = GetHandle();
  // Hidden (tray) and minimized are handled elsewhere; the start-up cloak is
  // not an occlusion (the loader must animate when the window appears).
  if (self == nullptr || !revealed() || !IsWindowVisible(self) ||
      IsIconic(self)) {
    return false;
  }
  if (IsCloaked(self)) {
    return true;  // On another virtual desktop.
  }
  // Always on top (mini window): nothing normal can cover it.
  if (GetWindowLongPtr(self, GWL_EXSTYLE) & WS_EX_TOPMOST) {
    return false;
  }
  HWND front = GetForegroundWindow();
  if (front == nullptr || front == self) {
    return false;
  }
  DWORD front_process = 0;
  GetWindowThreadProcessId(front, &front_process);
  if (front_process == GetCurrentProcessId() || !IsWindowVisible(front) ||
      IsIconic(front) || IsCloaked(front)) {
    return false;
  }
  RECT own = {};
  RECT cover = {};
  if (!FrameBounds(self, &own) || !FrameBounds(front, &cover)) {
    return false;
  }
  // Only a front window that lies over all of this one counts (for example
  // a maximised or full-screen app); partly covered windows stay animated.
  return cover.left <= own.left && cover.top <= own.top &&
         cover.right >= own.right && cover.bottom >= own.bottom;
}

void FlutterWindow::UpdateOcclusion() {
  const bool occluded = IsFullyCovered();
  if (occluded == occluded_ || !window_occlusion_channel_) {
    return;
  }
  occluded_ = occluded;
  window_occlusion_channel_->InvokeMethod(
      "occluded", std::make_unique<flutter::EncodableValue>(occluded));
}
