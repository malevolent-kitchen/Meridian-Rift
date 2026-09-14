Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class CdnNative {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f,uint x,uint y,uint d,UIntPtr e);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h,int n);
  public delegate bool EnumProc(IntPtr h, IntPtr p);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr p);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Rect r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  public struct Rect { public int Left,Top,Right,Bottom; }
}
'@
function Get-CdnWindows([int[]]$ProcessIds) {
  $script:diagWindowRows = [System.Collections.Generic.List[object]]::new()
  [CdnNative]::EnumWindows({param($h,$p)
    [uint32]$windowPid = 0
    [void][CdnNative]::GetWindowThreadProcessId($h,[ref]$windowPid)
    if($windowPid -in $ProcessIds) {
      $title = [System.Text.StringBuilder]::new(1024)
      [void][CdnNative]::GetWindowText($h,$title,1024)
      $rect = [CdnNative+Rect]::new()
      [void][CdnNative]::GetWindowRect($h,[ref]$rect)
      $script:diagWindowRows.Add([pscustomobject]@{Handle=$h.ToInt64();ProcessId=$windowPid;Visible=[CdnNative]::IsWindowVisible($h);Title=$title.ToString();Width=$rect.Right-$rect.Left;Height=$rect.Bottom-$rect.Top})
    }
    return $true
  },[IntPtr]::Zero) | Out-Null
  return $script:diagWindowRows
}
function Save-CdnWindow([long]$Handle,[string]$Path) {
  $rect=[CdnNative+Rect]::new()
  [void][CdnNative]::GetWindowRect([IntPtr]$Handle,[ref]$rect)
  $bitmap=[System.Drawing.Bitmap]::new($rect.Right-$rect.Left,$rect.Bottom-$rect.Top)
  $graphics=[System.Drawing.Graphics]::FromImage($bitmap)
  $dc=$graphics.GetHdc()
  $ok=[CdnNative]::PrintWindow([IntPtr]$Handle,$dc,2)
  $graphics.ReleaseHdc($dc)
  $bitmap.Save($Path,[System.Drawing.Imaging.ImageFormat]::Png)
  $graphics.Dispose(); $bitmap.Dispose()
  [pscustomobject]@{Saved=$Path;PrintWindow=$ok}
}
function Get-CdnControls([long]$Handle) {
  $window=[System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$Handle)
  $window.FindAll([System.Windows.Automation.TreeScope]::Descendants,[System.Windows.Automation.Condition]::TrueCondition) | ForEach-Object {
    $d=$_.Current
    if($d.Name -or $d.NativeWindowHandle) { [pscustomobject]@{Name=$d.Name;Type=$d.ControlType.ProgrammaticName;Id=$d.AutomationId;Handle=$d.NativeWindowHandle;Bounds=$d.BoundingRectangle.ToString()} }
  }
}

function Click-CdnPoint([long]$Handle,[int]$X,[int]$Y) {
  $rect=[CdnNative+Rect]::new()
  [void][CdnNative]::GetWindowRect([IntPtr]$Handle,[ref]$rect)
  [void][CdnNative]::SetCursorPos($rect.Left+$X,$rect.Top+$Y)
  [CdnNative]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
  [CdnNative]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
}
