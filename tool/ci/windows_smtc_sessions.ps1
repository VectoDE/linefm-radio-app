# Prints the media sessions that Windows currently knows (System Media
# Transport Controls) as JSON: app, title, artist, playback status.
# Needs Windows PowerShell 5.1 (powershell.exe); the WinRT projection is not
# available in PowerShell 7. Used by integration_test/windows_smtc_test.dart.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() |
  Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
  })[0]

function Wait-Operation($operation, [Type]$resultType) {
  $task = $asTask.MakeGenericMethod($resultType).Invoke($null, @($operation))
  [void]$task.Wait(-1)
  return $task.Result
}

$managerType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager,
  Windows.Media.Control, ContentType = WindowsRuntime]
$propsType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties,
  Windows.Media.Control, ContentType = WindowsRuntime]
$manager = Wait-Operation ($managerType::RequestAsync()) $managerType

$sessions = @()
foreach ($session in $manager.GetSessions()) {
  $props = Wait-Operation ($session.TryGetMediaPropertiesAsync()) $propsType
  $sessions += [pscustomobject]@{
    app    = $session.SourceAppUserModelId
    title  = $props.Title
    artist = $props.Artist
    status = $session.GetPlaybackInfo().PlaybackStatus.ToString()
  }
}
ConvertTo-Json -InputObject @($sessions) -Compress
