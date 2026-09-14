param([string]$Trial)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\native.ps1"
$info=Get-Content -LiteralPath (Join-Path $PSScriptRoot ($Trial+'-start.json')) | ConvertFrom-Json
$deadline=[DateTimeOffset]::Now.AddSeconds(75)
while([DateTimeOffset]::Now -lt $deadline) {
$windows=@(Get-CdnWindows @($info.ProcessId) | Where-Object {$_.Visible -and $_.Title -eq '' -and $_.Width -ge 800 -and $_.Height -ge 600})
foreach($window in $windows) {
$controls=@(Get-CdnControls $window.Handle)
if($controls | Where-Object {$_.Name -match 'Character Setup|Character Preferences|Giz Gunnar'}) {
[pscustomobject]@{event='setup_rendered';at=(Get-Date).ToString('o');window=$window;matchingControls=@($controls | Where-Object {$_.Name -match 'Character Setup|Character Preferences|Giz Gunnar'} | Select-Object -First 5 Name,Type)} | ConvertTo-Json -Compress -Depth 4 | Tee-Object -FilePath (Join-Path $PSScriptRoot ($Trial+'-timeline.jsonl')) -Append
Save-CdnWindow $window.Handle (Join-Path $PSScriptRoot ($Trial+'-setup-rendered.png'))
return
}
}
Start-Sleep -Seconds 1
}
[pscustomobject]@{event='setup_not_rendered_within_capture_window';at=(Get-Date).ToString('o')} | ConvertTo-Json -Compress | Tee-Object -FilePath (Join-Path $PSScriptRoot ($Trial+'-timeline.jsonl')) -Append
