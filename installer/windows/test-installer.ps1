<#
.SYNOPSIS
  Prueft den Windows-Installer auf einem echten Windows (CI-Runner):
  Installation, Start der App, Update mit laufender App und Erhalt der
  Einstellungen, Downgrade-Sperre, Oberflaeche, Deinstallation (mit und
  ohne Nutzerdaten), Installation fuer alle Benutzer.

.DESCRIPTION
  Veraendert das System (Registry HKCU/HKLM, Programme-Ordner). Nur auf
  Wegwerf-Maschinen wie GitHub-Runnern ausfuehren. "Alle Benutzer" braucht
  Administratorrechte (auf GitHub-Runnern vorhanden).

  Bildschirmfotos und Protokolle landen in -ArtifactDir.
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$Setup,
  [Parameter(Mandatory = $true)][string]$OldSetup,
  [Parameter(Mandatory = $true)][string]$Version,
  # Version der aelteren Test-setup.exe (vom Workflow erzeugt, kleiner als $Version).
  [string]$OldVersion = '0.0.0-0',
  [string]$ArtifactDir = 'build/installer-test'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Setup = (Resolve-Path $Setup).Path
$OldSetup = (Resolve-Path $OldSetup).Path
New-Item -ItemType Directory -Force -Path $ArtifactDir | Out-Null
$ArtifactDir = (Resolve-Path $ArtifactDir).Path
$shots = Join-Path $ArtifactDir 'screenshots'
$logs = Join-Path $ArtifactDir 'logs'
New-Item -ItemType Directory -Force -Path $shots, $logs | Out-Null

$appId = '{6F3B1E52-8C4A-4D7E-9A21-5B0C7D3E91F4}'
$exeName = 'linefm_radio.exe'
$product = 'LINEFM Radio'
$userKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$appId"
$machineKey = "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$appId"
$userDir = Join-Path $env:LOCALAPPDATA "Programs\$product"
$machineDir = Join-Path $env:ProgramFiles $product

$results = [System.Collections.Generic.List[object]]::new()
$failed = 0

function Check([string]$name, [bool]$ok, [string]$detail = '') {
  $script:results.Add([pscustomobject]@{ Test = $name; Ok = $ok; Detail = $detail })
  if ($ok) {
    Write-Host "OK    $name $detail"
  } else {
    Write-Host "::error::FEHLER $name $detail"
    $script:failed++
  }
}

function Run([string]$exe, [string[]]$arguments, [string]$log) {
  $all = @($arguments) + @("/LOG=`"$(Join-Path $logs $log)`"")
  $p = Start-Process -FilePath $exe -ArgumentList $all -Wait -PassThru -WindowStyle Hidden
  return $p.ExitCode
}

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Shot([string]$name) {
  try {
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
    $path = Join-Path $shots "$name.png"
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host "Bildschirmfoto: $path"
  } catch {
    Write-Host "::warning::Bildschirmfoto $name nicht moeglich: $($_.Exception.Message)"
  }
}

function DataDir([string]$exe) {
  # Wie path_provider_windows: %APPDATA%\CompanyName\ProductName der EXE.
  $info = (Get-Item $exe).VersionInfo
  return Join-Path $env:APPDATA (Join-Path $info.CompanyName $info.ProductName)
}

function RegValue([string]$key, [string]$name) {
  try { return (Get-ItemProperty -Path $key -Name $name -ErrorAction Stop).$name } catch { return $null }
}

function Get-AppProcess { Get-Process -Name 'linefm_radio' -ErrorAction SilentlyContinue }

# --- 1. Parameter und Integritaet ------------------------------------------
Check 'Unbekannter Parameter -> Exit 1' ((Run $Setup @('/S', '/GIBTESNICHT') 'badargs.log') -eq 1)

$corrupt = Join-Path $env:RUNNER_TEMP 'setup-corrupt.exe'
if (-not $env:RUNNER_TEMP) { $corrupt = Join-Path $env:TEMP 'setup-corrupt.exe' }
$bytes = [System.IO.File]::ReadAllBytes($Setup)
$bytes[[int]($bytes.Length * 0.6)] = $bytes[[int]($bytes.Length * 0.6)] -bxor 0xFF
[System.IO.File]::WriteAllBytes($corrupt, $bytes)
$code = Run $corrupt @('/S') 'corrupt.log'
Check 'Manipulierte Nutzlast -> Exit 4 (Hash-Pruefung)' ($code -eq 4) "Exit $code"
Check 'Manipulierte Nutzlast installiert nichts' (-not (Test-Path $userKey))
Remove-Item $corrupt -Force

# --- 2. Erstinstallation (alte Version, nur fuer mich) ----------------------
$code = Run $OldSetup @('/S') 'install-old.log'
Check "Installation $OldVersion still, pro Benutzer -> Exit 0" ($code -eq 0) "Exit $code"
$exe = Join-Path $userDir $exeName
Check 'Programmdatei vorhanden' (Test-Path $exe) $exe
Check 'uninstall.exe vorhanden' (Test-Path (Join-Path $userDir 'uninstall.exe'))
Check 'Kein Admin-Eintrag (HKLM)' (-not (Test-Path $machineKey))
Check 'Apps & Features: Version' ((RegValue $userKey 'DisplayVersion') -eq $OldVersion)
Check 'Apps & Features: Herausgeber LineFM Studios' ((RegValue $userKey 'Publisher') -eq 'LineFM Studios')
$uninstallString = RegValue $userKey 'UninstallString'
Check 'UninstallString in Anfuehrungszeichen' ($uninstallString -like '"*uninstall.exe"') $uninstallString
Check 'QuietUninstallString /S' ((RegValue $userKey 'QuietUninstallString') -like '"*uninstall.exe" /S')
$command = RegValue 'HKCU:\Software\Classes\linefm\shell\open\command' '(default)'
Check 'Link-Schema linefm:// registriert' ($command -eq "`"$exe`" `"%1`"") $command
Check 'URL Protocol gesetzt' ($null -ne (RegValue 'HKCU:\Software\Classes\linefm' 'URL Protocol'))
Check 'App Paths' ((RegValue "HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\$exeName" '(default)') -eq $exe)
$startLnk = Join-Path ([Environment]::GetFolderPath('Programs')) "$product.lnk"
$deskLnk = Join-Path ([Environment]::GetFolderPath('Desktop')) "$product.lnk"
Check 'Startmenue-Verknuepfung' (Test-Path $startLnk)
Check 'Desktop-Verknuepfung' (Test-Path $deskLnk)
Check 'Kein Autostart (Standard)' ($null -eq (RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' $product))

# Einstellungen simulieren (Datei im Datenordner der App).
$dataDir = DataDir $exe
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$marker = Join-Path $dataDir 'installer-test-marker.json'
'{"favorites":["main"]}' | Set-Content -Path $marker -Encoding utf8
Write-Host "Datenordner der App: $dataDir"

# Screen reader flag (SPI_SETSCREENREADER), as Narrator sets it. Flutter
# checks it to decide whether to build its accessibility tree.
Add-Type -Namespace LfTest -Name Spi -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true)] public static extern bool SystemParametersInfoW(uint a, uint u, IntPtr p, uint f);
'@
function Set-ScreenReaderFlag([bool]$on) {
  [void][LfTest.Spi]::SystemParametersInfoW(0x0047, [uint32]$(if ($on) { 1 } else { 0 }), [IntPtr]::Zero, 0x3)
}
function Dump-Uia([IntPtr]$hwnd, [string]$label) {
  try {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $w = [System.Windows.Automation.TreeWalker]::RawViewWalker
    $stack = New-Object System.Collections.Stack
    $stack.Push(@([System.Windows.Automation.AutomationElement]::FromHandle($hwnd), 0))
    $n = 0
    while ($stack.Count -gt 0 -and $n -lt 400) {
      $item = $stack.Pop(); $el = $item[0]; $d = $item[1]; $n++
      $c = $el.Current
      Add-Content -Path (Join-Path $ArtifactDir "uia-$label.txt") -Value ("{0}{1} | {2} | {3}" -f (' ' * $d), $c.ControlType.ProgrammaticName, $c.Name, $c.ClassName)
      $ch = $w.GetFirstChild($el)
      while ($ch) { $stack.Push(@($ch, $d + 1)); $ch = $w.GetNextSibling($ch) }
    }
    Write-Host "UIA ${label}: $n Elemente"
  } catch { Write-Host "::warning::UIA-Dump ${label}: $($_.Exception.Message)" }
}

# --- 3. Start der App --------------------------------------------------------
$app = Start-Process -FilePath $exe -PassThru
Start-Sleep -Seconds 15
$alive = -not $app.HasExited
Check 'App startet und laeuft nach 15 s' ($alive -or $app.ExitCode -eq 0) ($(if ($alive) { 'laeuft' } else { "beendet mit $($app.ExitCode)" }))
Shot '10-app-gestartet'
if ($alive) { $app.Refresh(); Dump-Uia $app.MainWindowHandle 'app' }

# --- 4. Update mit laufender App --------------------------------------------
$code = Run $Setup @('/S') 'update.log'
Check "Update auf $Version (App lief) -> Exit 0" ($code -eq 0) "Exit $code"
Check 'Update: neue Version eingetragen' ((RegValue $userKey 'DisplayVersion') -eq $Version) (RegValue $userKey 'DisplayVersion')
Check 'Update: laufende App wurde beendet' ($null -eq (Get-AppProcess))
Check 'Update: Einstellungen erhalten' (Test-Path $marker)
Check 'Update: gleicher Ordner' ((RegValue $userKey 'InstallLocation') -eq $userDir)
Check 'Update: Verknuepfungen bleiben' ((Test-Path $startLnk) -and (Test-Path $deskLnk))
Check 'Update: keine Sicherungsdateien uebrig' (@(Get-ChildItem $userDir -Recurse -Filter '*.lf*' -ErrorAction SilentlyContinue).Count -eq 0)

# --- 5. Downgrade-Sperre -----------------------------------------------------
$code = Run $OldSetup @('/S') 'downgrade.log'
Check 'Downgrade ohne /ALLOWDOWNGRADE -> Exit 6' ($code -eq 6) "Exit $code"
Check 'Downgrade aendert nichts' ((RegValue $userKey 'DisplayVersion') -eq $Version)

# --- 6. Anderer Bereich gesperrt --------------------------------------------
$code = Run $Setup @('/S', '/ALLUSERS') 'otherscope.log'
Check 'Alle Benutzer bei vorhandener Benutzer-Installation -> Exit 12' ($code -eq 12) "Exit $code"

# --- 7. Oberflaeche ----------------------------------------------------------
Set-ScreenReaderFlag $true
$gui = Start-Process -FilePath $Setup -PassThru
$window = $null
for ($i = 0; $i -lt 60 -and -not $window; $i++) {
  Start-Sleep -Milliseconds 500
  $window = Get-Process -Name 'linefm_setup' -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
}
Check 'Oberflaeche oeffnet ein Fenster' ($null -ne $window) ($(if ($window) { $window.MainWindowTitle } else { 'kein Fenster' }))
Start-Sleep -Seconds 2
Shot '20-setup-willkommen'

$guiExit = $null
if ($window) {
  try {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    Add-Type -Namespace LfTest -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowExW(IntPtr p, IntPtr a, string c, string w);
[DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
'@
    [void][LfTest.Win]::SetForegroundWindow($window.MainWindowHandle)
    # Flutter haengt seine Knoten an das Kindfenster FLUTTERVIEW. Die Anfrage
    # direkt an dieses Fenster schaltet die Semantik im Embedder ein.
    $viewHwnd = [LfTest.Win]::FindWindowExW($window.MainWindowHandle, [IntPtr]::Zero, 'FLUTTERVIEW', [NullString]::Value)
    $target = if ($viewHwnd -ne [IntPtr]::Zero) { $viewHwnd } else { $window.MainWindowHandle }
    # The Flutter embedder only enables semantics on the first accessibility
    # request (WM_GETOBJECT) and answers it with the plain HWND provider. Ask
    # once, give the framework time to send its tree, then fetch a fresh
    # element on every attempt instead of reusing the cached first one.
    [void][LfTest.Win]::SendMessageW($target, 0x003D, [IntPtr]::Zero, [IntPtr](-25))
    Start-Sleep -Seconds 3
    function FreshRoot { [System.Windows.Automation.AutomationElement]::FromHandle($target) }
    $root = FreshRoot
    $walker = [System.Windows.Automation.TreeWalker]::RawViewWalker
    function RawFind($el, [string]$name, [int]$depth) {
      if ($depth -gt 40) { return $null }
      $child = $walker.GetFirstChild($el)
      while ($child) {
        if ($child.Current.Name -eq $name) { return $child }
        $hit = RawFind $child $name ($depth + 1)
        if ($hit) { return $hit }
        $child = $walker.GetNextSibling($child)
      }
      return $null
    }
    function RawDump($el, [int]$depth) {
      if ($depth -gt 40) { return }
      $child = $walker.GetFirstChild($el)
      while ($child) {
        $c = $child.Current
        $line = "{0}{1} | {2} | {3}" -f (' ' * $depth), $c.ControlType.ProgrammaticName, $c.Name, $c.ClassName
        Write-Host "UIA: $line"
        Add-Content -Path (Join-Path $ArtifactDir 'uia-tree.txt') -Value $line
        RawDump $child ($depth + 1)
        $child = $walker.GetNextSibling($child)
      }
    }
    function FindButton([string[]]$names) {
      for ($t = 0; $t -lt 30; $t++) {
        $root = FreshRoot
        foreach ($n in $names) {
          # Flutter meldet Knoepfe mit dem Beschriftungstext als Name; der
          # Steuerelementtyp schwankt je nach Version, deshalb nur der Name.
          $el = RawFind $root $n 0
          if ($el) { return $el }
        }
        Start-Sleep -Milliseconds 500
      }
      return $null
    }
    function Invoke-El($el) {
      $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    }
    $next = FindButton @('Next', 'Weiter')
    if (-not $next) {
      # Diagnose: alle benannten Elemente der Oberflaeche ausgeben.
      Write-Host "UIA: FLUTTERVIEW-HWND $viewHwnd, Wurzel $($root.Current.ClassName)"
      RawDump (FreshRoot) 0
      RawDump ([System.Windows.Automation.AutomationElement]::FromHandle($window.MainWindowHandle)) 0
    }
    # Independent check with Microsoft's Axe.Windows scanner (result and
    # UIA snapshot land in the artifact).
    $axeOk = $false
    if ($env:AXE_CLI -and (Test-Path $env:AXE_CLI)) {
      $axeOut = Join-Path $ArtifactDir 'axe'
      New-Item -ItemType Directory -Force -Path $axeOut | Out-Null
      $axeLog = & $env:AXE_CLI --processId $window.Id --outputDirectory $axeOut --verbosity verbose 2>&1
      $axeLog | Set-Content -Path (Join-Path $axeOut 'axe-cli.txt') -Encoding utf8
      $axeExit = $LASTEXITCODE
      $axeLog | ForEach-Object { Write-Host "AXE: $_" }
      $axeOk = ($axeExit -eq 0) -and (($axeLog -join "`n") -match '(?m)^0 errors were found')
    }
    # Mandatory accessibility gate: Axe.Windows reports no errors.
    Check 'Accessibility: Axe.Windows ohne Fehler' $axeOk
    # Informational only: on hosted runners the Flutter UIA tree stays
    # empty, also for the unchanged app runner. The tree dump stays in the
    # artifact; the real screen reader check is tracked separately.
    if ($null -eq $next) {
      Write-Host 'UIA: button "Next" not reachable on this runner; tree dump in artifact'
    }
    if ($next) {
      Invoke-El $next
      Start-Sleep -Seconds 2
      Shot '21-setup-lizenz'
    }
    $cancel = FindButton @('Cancel', 'Abbrechen')
    if ($cancel) {
      Invoke-El $cancel
      Start-Sleep -Seconds 1
      Shot '22-setup-abbrechen-frage'
      $yes = FindButton @('Yes, cancel', 'Ja, abbrechen')
      if ($yes) { Invoke-El $yes }
    }
    if ($gui.WaitForExit(20000)) { $guiExit = $gui.ExitCode }
  } catch {
    Write-Host "::warning::UI-Automation: $($_.Exception.Message)"
  }
  if ($null -eq $guiExit -and -not $gui.HasExited) {
    # Tastaturweg: Fenster schliessen (wie Alt+F4) oeffnet die Rueckfrage,
    # Fokus liegt auf "Nein", Tab wechselt zu "Ja, abbrechen", Enter bestaetigt.
    Write-Host 'Abbrechen ueber die Tastatur'
    [void]$window.CloseMainWindow()
    Start-Sleep -Seconds 2
    Shot '22-setup-abbrechen-frage'
    $shell = New-Object -ComObject WScript.Shell
    [void][LfTest.Win]::SetForegroundWindow($window.MainWindowHandle)
    $shell.SendKeys('{TAB}')
    Start-Sleep -Milliseconds 500
    $shell.SendKeys('{ENTER}')
    if ($gui.WaitForExit(20000)) { $guiExit = $gui.ExitCode }
  }
}
Set-ScreenReaderFlag $false
Check 'Oberflaeche: Abbrechen beendet mit Exit 2' ($guiExit -eq 2) "Exit $guiExit"
if (-not $gui.HasExited) {
  Stop-Process -Id $gui.Id -Force -ErrorAction SilentlyContinue
  Get-Process -Name 'linefm_setup' -ErrorAction SilentlyContinue | Stop-Process -Force
}
Check 'Abbruch in der Oberflaeche aendert nichts' ((RegValue $userKey 'DisplayVersion') -eq $Version)

# --- 8. Deinstallation, Daten bleiben ---------------------------------------
$uninstaller = Join-Path $userDir 'uninstall.exe'
$code = Run $uninstaller @('/S') 'uninstall.log'
Check 'Deinstallation still -> Exit 0' ($code -eq 0) "Exit $code"
Start-Sleep -Seconds 2
Check 'Deinstallation: Ordner entfernt' (-not (Test-Path $userDir)) $userDir
Check 'Deinstallation: Apps-&-Features-Eintrag entfernt' (-not (Test-Path $userKey))
Check 'Deinstallation: Link-Schema entfernt' (-not (Test-Path 'HKCU:\Software\Classes\linefm'))
Check 'Deinstallation: App Paths entfernt' (-not (Test-Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\$exeName"))
Check 'Deinstallation: Verknuepfungen entfernt' (-not (Test-Path $startLnk) -and -not (Test-Path $deskLnk))
Check 'Deinstallation ohne Wunsch: Einstellungen bleiben' (Test-Path $marker)

# --- 9. Neu installieren, Deinstallation mit Nutzerdaten --------------------
$code = Run $Setup @('/S', '/DESKTOPSHORTCUT=0', '/AUTOSTART=1') 'reinstall.log'
Check 'Neuinstallation mit Optionen -> Exit 0' ($code -eq 0) "Exit $code"
Check 'Option: keine Desktop-Verknuepfung' (-not (Test-Path $deskLnk))
Check 'Option: Autostart eingetragen' ((RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' $product) -eq "`"$exe`"")
$code = Run $uninstaller @('/S', '/DELETEUSERDATA') 'uninstall-data.log'
Check 'Deinstallation /DELETEUSERDATA -> Exit 0' ($code -eq 0) "Exit $code"
Start-Sleep -Seconds 2
Check 'Nutzerdaten geloescht' (-not (Test-Path $marker))
Check 'Autostart entfernt' ($null -eq (RegValue 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' $product))

# --- 9b. UI engine path (named pipe), as the setup UI drives it ------
# The silent runs above use the console reporter. The setup UI instead starts
# "--engine install --pipe <name>" and reads protocol lines from a pipe; that
# path deadlocked in v0.1.0-alpha.7/8 and no step covered it. This harness
# plays the UI side (pipe server with a read always pending, like
# engine_bridge.cpp) and fails if any step stalls: connect, each line, result
# and process exit all have their own timeout.
function Invoke-EnginePipe([string]$exe, [string[]]$engineArgs, [string]$label,
                           [int]$ConnectTimeout = 30, [int]$LineTimeout = 60,
                           [int]$ExitTimeout = 60) {
  $name = 'linefm-ci-' + [guid]::NewGuid().ToString('N')
  $server = New-Object System.IO.Pipes.NamedPipeServerStream($name,
    [System.IO.Pipes.PipeDirection]::InOut, 1,
    [System.IO.Pipes.PipeTransmissionMode]::Byte,
    [System.IO.Pipes.PipeOptions]::Asynchronous)
  # Start-Process does not quote array elements; paths contain spaces.
  $argLine = (@('--engine', $engineArgs[0], '--pipe', $name) + @($engineArgs | Select-Object -Skip 1) |
    ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join ' '
  $proc = Start-Process -FilePath $exe -ArgumentList $argLine -PassThru -WindowStyle Hidden
  $lines = [System.Collections.Generic.List[string]]::new()
  $result = $null
  $stall = $null
  try {
    if (-not $server.WaitForConnectionAsync().Wait($ConnectTimeout * 1000)) {
      $stall = "no pipe connection within $ConnectTimeout s"
    } else {
      $reader = New-Object System.IO.StreamReader($server, [System.Text.Encoding]::UTF8)
      while ($true) {
        $task = $reader.ReadLineAsync()
        if (-not $task.Wait($LineTimeout * 1000)) {
          $last = if ($lines.Count) { $lines[$lines.Count - 1] } else { '<none>' }
          $stall = "no line for $LineTimeout s after '$last'"
          break
        }
        $line = $task.Result
        if ($null -eq $line) { break }
        $lines.Add($line)
        if ($line -match '^running') {
          # Same answer the UI gives after the user confirms.
          $bytes = [System.Text.Encoding]::UTF8.GetBytes("close`n")
          $server.Write($bytes, 0, $bytes.Length); $server.Flush()
        }
        if ($line -match '^result (\d+)') { $result = [int]$Matches[1] }
      }
    }
    if (-not $stall -and -not $proc.WaitForExit($ExitTimeout * 1000)) {
      $stall = "engine did not exit within $ExitTimeout s after closing the pipe"
    }
  } finally {
    $lines | Set-Content -Path (Join-Path $logs "pipe-$label.log") -Encoding utf8
    if (-not $proc.HasExited) {
      Shot "pipe-$label-stalled"
      Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    }
    $server.Dispose()
  }
  return [pscustomobject]@{
    Stall = $stall; Result = $result; Lines = $lines
    Exit = $(if ($proc.HasExited) { $proc.ExitCode } else { $null })
  }
}

$pipe = Invoke-EnginePipe $Setup @('install', '--scope', 'user', '--desktop', '1',
  '--startmenu', '1', '--autostart', '0') 'install'
Check 'UI engine path: install does not stall' ($null -eq $pipe.Stall) "$($pipe.Stall)"
$hasProtocol = (@($pipe.Lines -match '^hello').Count -gt 0) -and
  (@($pipe.Lines -match '^phase ').Count -gt 0) -and (@($pipe.Lines -match '^progress ').Count -gt 0)
Check 'UI engine path: hello, phase and progress lines arrive' $hasProtocol "$($pipe.Lines.Count) lines"
Check 'UI engine path: install result 0 and exit 0' ($pipe.Result -eq 0 -and $pipe.Exit -eq 0) "result $($pipe.Result), exit $($pipe.Exit)"
Check 'UI engine path: app installed' (Test-Path (Join-Path $userDir $exeName))
# The UI runs the uninstaller from a temp copy (phase 2), never from the
# folder it deletes.
$uninstCopyDir = Join-Path $env:TEMP ('linefm-ci-uninst-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $uninstCopyDir | Out-Null
$uninstCopy = Join-Path $uninstCopyDir 'uninstall.exe'
Copy-Item (Join-Path $userDir 'uninstall.exe') $uninstCopy
$pipe = Invoke-EnginePipe $uninstCopy @('uninstall', '--target', $userDir, '--delete-user-data') 'uninstall'
Check 'UI engine path: uninstall does not stall' ($null -eq $pipe.Stall) "$($pipe.Stall)"
Check 'UI engine path: uninstall result 0' ($pipe.Result -eq 0) "result $($pipe.Result), exit $($pipe.Exit)"
Start-Sleep -Seconds 2
Check 'UI engine path: entry removed' (-not (Test-Path $userKey))
Remove-Item -Recurse -Force $uninstCopyDir -ErrorAction SilentlyContinue

# --- 9c. Full install through the real setup UI -----------------------------
# setup.exe without arguments starts the setup UI exactly as a user does.
# LF_SETUP_AUTOPILOT makes the UI walk every page with the defaults (scope
# "just me"), save a picture of each page and exit with the engine's result,
# the same driver the macOS and Linux tests use. The progress page has its own
# timeout in the autopilot (exit 124); this step adds a hard limit for the
# whole run, so a hang fails the test instead of blocking the job.
$uiShots = Join-Path $shots 'ui-install'
New-Item -ItemType Directory -Force -Path $uiShots | Out-Null
$env:LF_SETUP_AUTOPILOT = $uiShots
$env:LF_SETUP_AUTOPILOT_SCOPE = 'user'
try {
  $ui = Start-Process -FilePath $Setup -PassThru
  # Reading the handle now keeps ExitCode available after the process ended.
  $null = $ui.Handle
} finally {
  Remove-Item Env:LF_SETUP_AUTOPILOT, Env:LF_SETUP_AUTOPILOT_SCOPE -ErrorAction SilentlyContinue
}
$uiDone = $ui.WaitForExit(420000)
if (-not $uiDone) {
  Shot 'ui-install-stalled'
  Stop-Process -Id $ui.Id -Force -ErrorAction SilentlyContinue
  Get-Process -Name 'linefm_setup' -ErrorAction SilentlyContinue | Stop-Process -Force
}
Check 'UI install: finishes within 7 minutes' $uiDone
Check 'UI install: exit 0' ($uiDone -and $ui.ExitCode -eq 0) "Exit $(if ($uiDone) { $ui.ExitCode } else { 'none' })"
Check 'UI install: app installed' (Test-Path (Join-Path $userDir $exeName))
Check 'UI install: entry with the new version' ((RegValue $userKey 'DisplayVersion') -eq $Version)
$pages = @(Get-ChildItem -Path $uiShots -Filter '*.png' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
foreach ($page in @('welcome', 'license', 'options', 'progress', 'done')) {
  Check "UI install: picture of the $page page" (@($pages -match "-$page\.png$").Count -gt 0)
}
Check 'UI install: no progress timeout' (@($pages -match 'progress-timeout').Count -eq 0)
Get-AppProcess | Stop-Process -Force -ErrorAction SilentlyContinue
$code = Run (Join-Path $userDir 'uninstall.exe') @('/S', '/DELETEUSERDATA') 'uninstall-after-ui.log'
Check 'UI install: silent uninstall afterwards -> exit 0' ($code -eq 0) "Exit $code"
Start-Sleep -Seconds 2

# --- 10. Alle Benutzer (Admin) ----------------------------------------------
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($admin) {
  $code = Run $Setup @('/S', '/ALLUSERS') 'install-machine.log'
  Check 'Installation fuer alle Benutzer -> Exit 0' ($code -eq 0) "Exit $code"
  Check 'Alle Benutzer: Program Files' (Test-Path (Join-Path $machineDir $exeName))
  Check 'Alle Benutzer: HKLM-Eintrag' ((RegValue $machineKey 'DisplayVersion') -eq $Version)
  Check 'Alle Benutzer: Link-Schema in HKLM' (Test-Path 'HKLM:\Software\Classes\linefm\shell\open\command')
  $code = Run (Join-Path $machineDir 'uninstall.exe') @('/S') 'uninstall-machine.log'
  Check 'Alle Benutzer: Deinstallation -> Exit 0' ($code -eq 0) "Exit $code"
  Start-Sleep -Seconds 2
  Check 'Alle Benutzer: Ordner und Eintrag entfernt' (-not (Test-Path $machineDir) -and -not (Test-Path $machineKey))
} else {
  Write-Host '::warning::Keine Administratorrechte, Test "alle Benutzer" uebersprungen'
}

# --- Bericht -----------------------------------------------------------------
$report = Join-Path $ArtifactDir 'bericht.md'
$lines = @('# Installer-Test', '', "setup.exe: $Version", '', '| Test | Ergebnis | Detail |', '|---|---|---|')
foreach ($r in $results) {
  $lines += "| $($r.Test) | $(if ($r.Ok) { 'OK' } else { 'FEHLER' }) | $($r.Detail -replace '\|', '/') |"
}
$lines | Set-Content -Path $report -Encoding utf8
if ($env:GITHUB_STEP_SUMMARY) {
  "### Windows-Installer: $($results.Count - $failed) von $($results.Count) Pruefungen OK" | Out-File -Append -FilePath $env:GITHUB_STEP_SUMMARY -Encoding utf8
}
Write-Host "$($results.Count - $failed) von $($results.Count) Pruefungen OK"
if ($failed -gt 0) { exit 1 }
