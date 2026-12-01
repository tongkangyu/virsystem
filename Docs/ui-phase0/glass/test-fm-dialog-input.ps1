param(
    [string]$Qml = "C:\Qt\6.9.3\msvc2022_64\bin\qml.exe",
    [string]$Probe = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\FileManagerDialogProbe.qml",
    [string]$Module = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\runtime-module",
    [string]$OutDir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class P0Fm {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, int data, UIntPtr extra);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static IntPtr[] Windows(int pid) {
    var list = new System.Collections.Generic.List<IntPtr>();
    EnumWindows((h,l)=>{ uint p; GetWindowThreadProcessId(h,out p); if(p==pid && IsWindowVisible(h)){ RECT r; GetWindowRect(h,out r); if(r.Right-r.Left>120 && r.Bottom-r.Top>80) list.Add(h);} return true; }, IntPtr.Zero);
    return list.ToArray();
  }
  public static void Click(int x, int y) {
    SetCursorPos(x,y); System.Threading.Thread.Sleep(80);
    mouse_event(0x0002,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(80);
    mouse_event(0x0004,0,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(250);
  }
  public static void ClickRelative(IntPtr h, int x, int y) {
    RECT r; GetWindowRect(h, out r); Click(r.Left+x, r.Top+y);
  }
}
"@
[P0Fm]::SetProcessDPIAware() | Out-Null
$env:PATH = "C:\Qt\6.9.3\msvc2022_64\bin;$env:PATH"
$env:QT_FORCE_STDERR_LOGGING = "1"
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Qml
$psi.Arguments = "-I `"$Module`" `"$Probe`""
$psi.WorkingDirectory = $WorkDir
$psi.UseShellExecute = $false
$psi.RedirectStandardError = $true
$psi.RedirectStandardOutput = $true
$p = [System.Diagnostics.Process]::Start($psi)
Start-Sleep -Milliseconds 2500
$p.Refresh()
$h = [IntPtr]$p.MainWindowHandle
if ($h -eq [IntPtr]::Zero) { throw "Main window not found" }
$handles = [P0Fm]::Windows($p.Id)
$lines = @("windows=$($handles.Count)")
$edits = @(); $buttons = @()
foreach ($wh in $handles) {
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($wh)
    $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    $lines += "window=$wh name=$($root.Current.Name)"
    foreach ($e in $all) {
        $ct = $e.Current.ControlType.ProgrammaticName
        if ($ct -eq 'ControlType.Edit') { $edits += $e }
        if ($ct -eq 'ControlType.Button') { $buttons += $e }
    }
}
$lines += "edits=$($edits.Count) buttons=$($buttons.Count)"
if ($edits.Count -gt 0) {
    $r = $edits[0].Current.BoundingRectangle
    $x = [int](($r.Left + $r.Right) / 2); $y = [int](($r.Top + $r.Bottom) / 2)
    [P0Fm]::SetForegroundWindow($h) | Out-Null
    [P0Fm]::Click($x, $y)
    try { $edits[0].SetFocus() } catch { }
    Start-Sleep -Milliseconds 200
    [System.Windows.Forms.SendKeys]::SendWait("abc")
    $lines += "clickedEdit=$x,$y"
} else {
    # Qt Quick Popup 没有暴露 UIA Edit；用截图坐标实际点击输入框。
    [P0Fm]::SetForegroundWindow($h) | Out-Null
    [P0Fm]::ClickRelative($h, 400, 16)
    Start-Sleep -Milliseconds 200
    [P0Fm]::ClickRelative($h, 200, 205)
    [System.Windows.Forms.SendKeys]::SendWait("abc")
    $lines += "clickedEditByCoordinate=200,205"
}
$ok = $null
foreach ($b in $buttons) {
    if ($b.Current.Name -match '确定|OK|Ok') { $ok = $b; break }
}
if (-not $ok -and $buttons.Count -gt 0) { $ok = $buttons[0] }
if ($ok) {
    $lines += "okButtonName=$($ok.Current.Name)"
    $ok.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    $lines += "okButton=invoked"
} else {
    # 同样回退到截图坐标点击标准“确定”。
    [P0Fm]::ClickRelative($h, 150, 460)
    $lines += "okButton=clickedByCoordinate"
}
$p.WaitForExit(10000) | Out-Null
$err = $p.StandardError.ReadToEnd()
$lines += "exit=$($p.ExitCode)"
$lines += "--- qml stderr ---"
$lines += $err
$lines | Set-Content -Encoding UTF8 (Join-Path $OutDir "fm-dialog-input.log")
Get-Content -Encoding UTF8 (Join-Path $OutDir "fm-dialog-input.log")
