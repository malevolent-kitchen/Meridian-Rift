param([string]$Trial,[int]$Duration=210)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\native.ps1"
$trialInfo=Get-Content -LiteralPath (Join-Path $PSScriptRoot ($Trial+'-start.json')) | ConvertFrom-Json
$trialPid=$trialInfo.ProcessId
$trialStart=[DateTimeOffset]::Parse($trialInfo.Started)
$deadline=[DateTimeOffset]::Now.AddSeconds($Duration)
$clicked=$false
$nextShot=0
$seenWindows=''
function Write-TrialEvent($data) { $data | ConvertTo-Json -Compress -Depth 5 | Tee-Object -FilePath (Join-Path $PSScriptRoot ($Trial+'-timeline.jsonl')) -Append }
while([DateTimeOffset]::Now -lt $deadline) {
  $elapsed=[Math]::Round(([DateTimeOffset]::Now-$trialStart).TotalSeconds,1)
  $windows=@(Get-CdnWindows @($trialPid) | Where-Object Visible)
  $windowKey=($windows | ForEach-Object {$_.Handle.ToString()+':'+$_.Title}) -join '|'
  $files=@(Get-ChildItem -LiteralPath 'C:\Users\Pol\Documents\BYOND\cache' -File | Where-Object {$_.Name -match '\.rsc$|^[A-F0-9]{8}$'} | Select-Object Name,Length)
  Write-TrialEvent ([pscustomobject]@{elapsed=$elapsed;event='sample';files=$files})
  if($windowKey -ne $seenWindows) {
    $seenWindows=$windowKey
    Write-TrialEvent ([pscustomobject]@{elapsed=$elapsed;event='windows';windows=$windows})
  }
  $main=$windows | Where-Object {$_.Title -like 'Meridian-Rift:*'} | Select-Object -First 1
  if($main -and !$clicked) {
    $element=[System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$main.Handle)
    $setup=$element.FindAll([System.Windows.Automation.TreeScope]::Descendants,[System.Windows.Automation.Condition]::TrueCondition) | Where-Object {$_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' -and $_.Current.Name -match '^SETUP CHARACTER'} | Select-Object -First 1
    if($setup) {
      $setup.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
      $clicked=$true
      Write-TrialEvent ([pscustomobject]@{elapsed=$elapsed;event='clicked_character_setup'})
    }
  }
  if($elapsed -ge $nextShot) {
    $nextShot=$elapsed+20
    foreach($window in $windows) {
      if($window.Width -gt 200 -and $window.Height -gt 200 -and $window.Title -ne 'Options and Messages') {
        $path=Join-Path $PSScriptRoot ($Trial+'-t'+[int]$elapsed+'-'+$window.Handle+'.png')
        Save-CdnWindow $window.Handle $path | Out-Null
      }
    }
  }
  Start-Sleep -Seconds 5
}
