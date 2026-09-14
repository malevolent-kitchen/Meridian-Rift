param([string]$Trial)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\native.ps1"
$info=Get-Content -LiteralPath (Join-Path $PSScriptRoot ($Trial+'-start.json')) | ConvertFrom-Json
$deadline=[DateTimeOffset]::Now.AddSeconds(60)
while([DateTimeOffset]::Now -lt $deadline) {
$windows=@(Get-CdnWindows @($info.ProcessId) | Where-Object Visible)
$dialog=$windows | Where-Object Title -eq 'Observe'
if($dialog) {
$yes=Get-CdnControls $dialog.Handle | Where-Object Name -eq 'Yes'
if(@($yes).Count -ne 1) {throw 'Expected one Yes control'}
$confirmed=Get-Date
[void][CdnNative]::PostMessage([IntPtr]$yes.Handle,0xF5,[IntPtr]::Zero,[IntPtr]::Zero)
[pscustomobject]@{event='confirmed_observe';at=$confirmed.ToString('o')} | ConvertTo-Json -Compress | Tee-Object -FilePath (Join-Path $PSScriptRoot ($Trial+'-timeline.jsonl')) -Append
foreach($waitSeconds in @(2,3,10,15)) {
Start-Sleep -Seconds $waitSeconds
$age=[int]((Get-Date)-$confirmed).TotalSeconds
$main=Get-CdnWindows @($info.ProcessId) | Where-Object {$_.Visible -and $_.Title -like 'Meridian-Rift:*'} | Select-Object -First 1
if($main) {Save-CdnWindow $main.Handle (Join-Path $PSScriptRoot ($Trial+'-observe-plus'+$age+'.png'))}
}
return
}
Start-Sleep -Seconds 1
}
throw 'Observe confirmation did not appear'
