param([Parameter(Mandatory=$true)][string]$Trial,[int[]]$CloseIds)
$ErrorActionPreference='Stop'
$diagRootPath='C:\Users\Pol\Documents\Meridian-Rift\build\cdn-diagnostics-20260914'
$diagCacheRoot=(Resolve-Path -LiteralPath 'C:\Users\Pol\Documents\BYOND\cache').Path
$diagBackupRoot=[IO.Path]::GetFullPath((Join-Path $diagRootPath ($Trial+'-previous-cache')))
if($diagCacheRoot -ne 'C:\Users\Pol\Documents\BYOND\cache' -or !$diagBackupRoot.StartsWith($diagRootPath+'\',[StringComparison]::OrdinalIgnoreCase)) {throw 'Unexpected paths'}
$activeByond=@(Get-Process byond,dreamseeker -ErrorAction SilentlyContinue | Where-Object {!$_.HasExited})
if(@($activeByond | Where-Object {$_.Id -notin $CloseIds}).Count) {throw 'Unexpected active BYOND instance'}
$activeByond | ForEach-Object {Stop-Process -Id $_.Id -ErrorAction SilentlyContinue}
Start-Sleep -Seconds 2
Get-CimInstance Win32_Process -Filter "Name = 'msedgewebview2.exe'" | Where-Object {$_.CommandLine -like '*C:\Users\Pol\Documents\BYOND\cache\WebView2*'} | ForEach-Object {Stop-Process -Id $_.ProcessId -ErrorAction SilentlyContinue}
Start-Sleep -Seconds 1
New-Item -ItemType Directory -Path $diagBackupRoot | Out-Null
foreach($item in Get-ChildItem -LiteralPath $diagCacheRoot -Force) {
  if($item.Name -eq '7E308F4F') {continue}
  if(!$item.FullName.StartsWith($diagCacheRoot+'\',[StringComparison]::OrdinalIgnoreCase) -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {throw 'Unexpected cache item'}
  Move-Item -LiteralPath $item.FullName -Destination $diagBackupRoot
}
$remaining=@(Get-ChildItem -LiteralPath $diagCacheRoot -Force)
if(@($remaining | Where-Object {$_.Name -ne '7E308F4F'}).Count) {throw 'Cache not reset'}
$netlog=Join-Path $diagRootPath ($Trial+'-netlog.json')
$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS='--log-net-log='+$netlog+' --net-log-capture-mode=Default'
$pager=Start-Process -FilePath 'C:\Program Files (x86)\BYOND\bin\byond.exe' -PassThru
Start-Sleep -Seconds 7
$resourceCaches=@(Get-ChildItem -LiteralPath $diagCacheRoot -Filter '*.rsc')
if($resourceCaches.Count) {throw 'Unexpected resource cache before game launch'}
$started=Get-Date
$seeker=Start-Process -FilePath 'C:\Program Files (x86)\BYOND\bin\dreamseeker.exe' -ArgumentList 'byond://mr.a13.info:1337/' -PassThru
[pscustomobject]@{Trial=$Trial;Started=$started.ToString('o');ProcessId=$seeker.Id;PagerId=$pager.Id;ResourceCachesBeforeLaunch=0;GameHtmlBeforeLaunch=0;FreshWebViewProfile=$true;PreservedOrphan='7E308F4F';PreviousCache=$diagBackupRoot} | ConvertTo-Json | Tee-Object -FilePath (Join-Path $diagRootPath ($Trial+'-start.json'))
