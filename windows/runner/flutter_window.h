#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

#include "win32_window.h"

// Identifier of the WM_COPYDATA message with which a second program start
// passes its command line to the first instance (single instance).
constexpr ULONG_PTR kSingleInstanceCopyData = 0x4C46;

// Fallback: reveal the cloaked window this long after the first frame even
// without the signal from Dart.
constexpr UINT_PTR kRevealTimerId = 0x4C47;
constexpr UINT kRevealFallbackMs = 2000;

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Channel de.linefm.app/single_instance (Dart: desktop_runtime_io.dart).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      single_instance_channel_;

  // Channel de.linefm.app/window_reveal (Dart: window_reveal.dart).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_reveal_channel_;

  // Channel de.linefm.app/window_occlusion (Dart: window_occlusion.dart).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_occlusion_channel_;

  // Hooks for foreground, move/size and minimize changes of any window and
  // for cloaking of this process's windows (virtual desktops).
  HWINEVENTHOOK system_events_hook_ = nullptr;
  HWINEVENTHOOK cloak_events_hook_ = nullptr;

  // Last value sent on window_occlusion_channel_.
  bool occluded_ = false;

  // Recomputes whether the window is fully covered and reports a change.
  void UpdateOcclusion();

  // true if the window is visible but nothing of it can be seen.
  bool IsFullyCovered();

  static void CALLBACK OnWinEvent(HWINEVENTHOOK hook, DWORD event, HWND hwnd,
                                  LONG id_object, LONG id_child,
                                  DWORD event_thread, DWORD event_time);
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
