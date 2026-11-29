# Checks the custom title bar of the release build in a real Windows session
# with operating system input (mouse and keyboard), not Flutter test gestures:
# window styles and DWM frame, WM_NCHITTEST results (maximize button and all
# edges), drag to move, resize at an edge, double-click to maximize and
# restore, Win+Left to snap. Screenshots and a result log go to the output
# folder. Exit code 1 if any check fails.
#
# Usage: pwsh windows-title-bar-probe.ps1 -Exe <linefm_radio.exe> -Out <folder>
param(
  [Parameter(Mandatory = $true)][string]$Exe,
  [Parameter(Mandatory = $true)][string]$Out
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$log = Join-Path $Out 'title-bar-probe.txt'
Set-Content -Path $log -Value "Windows title bar probe, $(Get-Date -Format o)"

Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class Probe {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string title);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetDpiForWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint p, out RECT r, uint f);
  [DllImport("user32.dll")] public static extern int GetWindowRgn(IntPtr h, IntPtr rgn);
  [DllImport("gdi32.dll")] public static extern IntPtr CreateRectRgn(int a, int b, int c, int d);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECT r, int s);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int s);
}
'@

[Probe]::SetProcessDPIAware() | Out-Null
$script:failures = 0

function Write-Log([string]$line) { Add-Content -Path $log -Value $line; Write-Output $line }
function Check([string]$name, [bool]$ok, [string]$detail) {
  $state = if ($ok) { 'PASS' } else { 'FAIL' }
  if (-not $ok) { $script:failures++ }
  Write-Log "$state $name - $detail"
}
function Get-Frame($h) {
  # Visible frame without the invisible resize borders (DWMWA_EXTENDED_FRAME_BOUNDS).
  $r = New-Object Probe+RECT
  [Probe]::DwmGetWindowAttribute($h, 9, [ref]$r, 16) | Out-Null
  return $r
}
function Format-Rect($r) { "($($r.Left),$($r.Top),$($r.Right),$($r.Bottom))" }
function Shot([string]$name) {
  $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
  $bmp = New-Object System.Drawing.Bitmap $vs.Width, $vs.Height
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($vs.Left, $vs.Top, 0, 0, $bmp.Size)
  $bmp.Save((Join-Path $Out "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}
function Hit($h, [int]$x, [int]$y) {
  $l = [IntPtr](($y -shl 16) -bor ($x -band 0xFFFF))
  return [int][Probe]::SendMessage($h, 0x84, [IntPtr]::Zero, $l)
}
function Click-At([int]$x, [int]$y) {
  [Probe]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 150
  [Probe]::mouse_event(0x2, 0, 0, 0, [UIntPtr]::Zero)
  [Probe]::mouse_event(0x4, 0, 0, 0, [UIntPtr]::Zero)
}
function Drag([int]$x, [int]$y, [int]$dx, [int]$dy) {
  [Probe]::SetCursorPos($x, $y) | Out-Null
  Start-Sleep -Milliseconds 300
  [Probe]::mouse_event(0x2, 0, 0, 0, [UIntPtr]::Zero)
  Start-Sleep -Milliseconds 200
  for ($i = 1; $i -le 20; $i++) {
    [Probe]::SetCursorPos($x + [int]($dx * $i / 20), $y + [int]($dy * $i / 20)) | Out-Null
    # A zero relative move queues a real mouse input event at the new position.
    [Probe]::mouse_event(0x1, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 30
  }
  Start-Sleep -Milliseconds 200
  [Probe]::mouse_event(0x4, 0, 0, 0, [UIntPtr]::Zero)
  Start-Sleep -Milliseconds 800
}
function DoubleClick([int]$x, [int]$y) {
  Click-At $x $y
  Start-Sleep -Milliseconds 80
  [Probe]::mouse_event(0x2, 0, 0, 0, [UIntPtr]::Zero)
  [Probe]::mouse_event(0x4, 0, 0, 0, [UIntPtr]::Zero)
  Start-Sleep -Milliseconds 1500
}
Add-Type -AssemblyName System.Windows.Forms

$proc = Start-Process -FilePath $Exe -PassThru
$h = [IntPtr]::Zero
for ($i = 0; $i -lt 90 -and ($h -eq [IntPtr]::Zero -or -not [Probe]::IsWindowVisible($h)); $i++) {
  Start-Sleep -Seconds 1
  $h = [Probe]::FindWindow([NullString]::Value, 'LINEFM | Radio')
}
if ($h -eq [IntPtr]::Zero) { Write-Log 'FAIL window not found'; exit 1 }
Start-Sleep -Seconds 10
$os = [Environment]::OSVersion.Version
$scale = [Probe]::GetDpiForWindow($h) / 96.0
Write-Log "OS $os, DPI scale $scale"

# Window styles: the caption, frame and maximize box keep snap, shadow and resize.
$style = [Probe]::GetWindowLong($h, -16)
Check 'WS_CAPTION' (($style -band 0xC00000) -eq 0xC00000) ('style 0x{0:X8}' -f $style)
Check 'WS_THICKFRAME' (($style -band 0x40000) -ne 0) 'resizable frame'
Check 'WS_MAXIMIZEBOX' (($style -band 0x10000) -ne 0) 'needed for snap layouts'
Check 'WS_SYSMENU' (($style -band 0x80000) -ne 0) 'system menu (Alt+Space)'
$nc = 0
[Probe]::DwmGetWindowAttribute($h, 1, [ref]$nc, 4) | Out-Null
Check 'DWM non-client rendering' ($nc -ne 0) "DWMWA_NCRENDERING_ENABLED=$nc (DWM draws frame and shadow)"
$rgn = [Probe]::CreateRectRgn(0, 0, 0, 0)
$rgnType = [Probe]::GetWindowRgn($h, $rgn)
Check 'No window region' ($rgnType -eq 0) "GetWindowRgn=$rgnType (0 = none, DWM rounds the corners on Windows 11)"

$r = New-Object Probe+RECT
[Probe]::GetWindowRect($h, [ref]$r) | Out-Null
$f = Get-Frame $h
Write-Log "window $(Format-Rect $r), frame $(Format-Rect $f)"
Check 'Invisible resize borders' (($f.Left - $r.Left) -gt 0) "outer border $($f.Left - $r.Left) px (frame shadow area)"
Shot 'probe-01-start'

# Hit tests in screen coordinates.
$bar = [int](20 * $scale)
$midY = [int](($f.Top + $f.Bottom) / 2)
$midX = [int](($f.Left + $f.Right) / 2)
$maxX = $f.Right - [int](69 * $scale)
$checks = @(
  @('maximize button', $maxX, ($f.Top + $bar), 9),
  @('left edge', ($f.Left - 3), $midY, 10),
  @('right edge', ($f.Right + 2), $midY, 11),
  @('top edge', $midX, ($f.Top + 1), 12),
  @('bottom edge', $midX, ($f.Bottom + 2), 15),
  @('bottom-right corner', ($f.Right + 2), ($f.Bottom + 2), 17)
)
# The maximize button registers its area after the first hover.
[Probe]::SetCursorPos($maxX, $f.Top + $bar) | Out-Null
Start-Sleep -Seconds 2
Shot 'probe-02-hover-maximize'
foreach ($c in $checks) {
  $got = Hit $h $c[1] $c[2]
  Check "WM_NCHITTEST $($c[0])" ($got -eq $c[3]) "at ($($c[1]),$($c[2])) got $got, expected $($c[3])"
}

# Drag the bar with the mouse.
$grabX = $f.Left + [int](300 * $scale)
$grabY = $f.Top + $bar
Click-At $grabX $grabY
Start-Sleep -Milliseconds 600
Drag $grabX $grabY 120 80
$f2 = Get-Frame $h
$moved = (($f2.Left - $f.Left) -ge 100) -and (($f2.Top - $f.Top) -ge 60)
Check 'Drag to move' $moved "frame $(Format-Rect $f) -> $(Format-Rect $f2)"
Shot 'probe-03-after-drag'

# Resize at the left edge, inwards: the runner screen is 1024 px wide and the
# window already as wide, so the default maximum track size stops it growing.
$w0 = $f2.Right - $f2.Left
$edgeY = [int](($f2.Top + $f2.Bottom) / 2)
Write-Log "hit test at the resize start ($($f2.Left - 3),$edgeY): $(Hit $h ($f2.Left - 3) $edgeY)"
Drag ($f2.Left - 3) $edgeY 100 0
$f3 = Get-Frame $h
$w1 = $f3.Right - $f3.Left
Check 'Resize at the left edge' (($w0 - $w1) -ge 80) "width $w0 -> $w1"
Shot 'probe-04-after-resize'

# Double-click maximizes, a second double-click restores.
DoubleClick ($f3.Left + [int](300 * $scale)) ($f3.Top + $bar)
Check 'Double-click maximizes' ([Probe]::IsZoomed($h)) "IsZoomed=$([Probe]::IsZoomed($h))"
Shot 'probe-05-maximized'
$fm = Get-Frame $h
DoubleClick ($fm.Left + [int](300 * $scale)) ($fm.Top + $bar)
$f4 = Get-Frame $h
Check 'Second double-click restores' (-not [Probe]::IsZoomed($h)) "frame $(Format-Rect $f4)"
Shot 'probe-06-restored'

# Win+Left snaps to the left half of the work area.
$wa = New-Object Probe+RECT
[Probe]::SystemParametersInfo(0x30, 0, [ref]$wa, 0) | Out-Null
Click-At ($f4.Left + [int](300 * $scale)) ($f4.Top + $bar)
Start-Sleep -Milliseconds 500
[Probe]::keybd_event(0x5B, 0, 0, [UIntPtr]::Zero)
[Probe]::keybd_event(0x25, 0, 0, [UIntPtr]::Zero)
[Probe]::keybd_event(0x25, 0, 2, [UIntPtr]::Zero)
[Probe]::keybd_event(0x5B, 0, 2, [UIntPtr]::Zero)
Start-Sleep -Seconds 2
$f5 = Get-Frame $h
$half = [int](($wa.Right - $wa.Left) / 2)
$snapped = ([Math]::Abs($f5.Left - $wa.Left) -le 2) -and ([Math]::Abs(($f5.Right - $f5.Left) - $half) -le 4) -and ([Math]::Abs(($f5.Bottom - $f5.Top) - ($wa.Bottom - $wa.Top)) -le 4)
Check 'Win+Left snaps to the left half' $snapped "work area $(Format-Rect $wa), frame $(Format-Rect $f5)"
Shot 'probe-07-snapped-left'

Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
Write-Log "Failures: $script:failures"
if ($script:failures -gt 0) { exit 1 }
