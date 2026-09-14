Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class CdnLogList {
[DllImport("user32.dll",CharSet=CharSet.Unicode,EntryPoint="SendMessageW")] public static extern IntPtr Send(IntPtr h,uint m,IntPtr w,IntPtr l);
[DllImport("user32.dll",CharSet=CharSet.Unicode,EntryPoint="SendMessageW")] public static extern IntPtr Text(IntPtr h,uint m,IntPtr w,StringBuilder s);
}
'@
function Get-CdnLogItems([long]$Handle) {
$count=[CdnLogList]::Send([IntPtr]$Handle,0x18B,[IntPtr]::Zero,[IntPtr]::Zero).ToInt32()
for($i=0;$i -lt $count;$i++) { $s=[System.Text.StringBuilder]::new(2048); [void][CdnLogList]::Text([IntPtr]$Handle,0x189,[IntPtr]$i,$s); [pscustomobject]@{Index=$i;Name=$s.ToString()} }
}
function Select-CdnLogItem([int]$ClientId,[string]$Name) {
$dialog=Get-CdnWindows @($ClientId) | Where-Object {$_.Visible -and $_.Title -eq 'Download'}
if(@($dialog).Count -ne 1) {throw 'Expected one log chooser'}
$controls=Get-CdnControls $dialog.Handle
$list=$controls | Where-Object Id -eq '1003'
$button=$controls | Where-Object Id -eq '1'
$item=Get-CdnLogItems $list.Handle | Where-Object Name -eq $Name
if(@($item).Count -ne 1) {throw "Exact item missing: $Name"}
[void][CdnLogList]::Send([IntPtr]$list.Handle,0x186,[IntPtr]$item.Index,[IntPtr]::Zero)
[void][CdnNative]::PostMessage([IntPtr]$button.Handle,0xF5,[IntPtr]::Zero,[IntPtr]::Zero)
Start-Sleep -Milliseconds 750
}
function Show-CdnLogItems([int]$ClientId) {
Get-CdnWindows @($ClientId) | Where-Object {$_.Visible -and $_.Title -eq 'Download'} | ForEach-Object {Get-CdnControls $_.Handle | Where-Object Id -eq '1003' | ForEach-Object {Get-CdnLogItems $_.Handle}}
}
