param(
    [string]$Qml = "C:\Qt\6.9.3\msvc2022_64\bin\qml.exe",
    [string]$Probe = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\GlassProbe.qml",
    [string]$Module = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\runtime-module",
    [string]$OutDir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

public class P0Win {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, int data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static IntPtr[] Windows(int pid) {
        var list = new List<IntPtr>();
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) {
                RECT r; GetWindowRect(h, out r);
                if (r.Right - r.Left > 150 && r.Bottom - r.Top > 100) list.Add(h);
            }
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }
    public static string Title(IntPtr h) { var s = new StringBuilder(256); GetWindowText(h, s, 256); return s.ToString(); }
    public static string Rect(IntPtr h) { RECT r; GetWindowRect(h, out r); return (r.Right-r.Left)+"x"+(r.Bottom-r.Top)+"@"+r.Left+","+r.Top; }
    public static void Capture(IntPtr h, string path) {
        RECT r; GetWindowRect(h, out r);
        int w=r.Right-r.Left, hh=r.Bottom-r.Top;
        using(var bmp=new Bitmap(w,hh)) using(var g=Graphics.FromImage(bmp)) {
            IntPtr hdc=g.GetHdc(); bool ok=PrintWindow(h,hdc,2); g.ReleaseHdc(hdc);
            if(!ok) g.CopyFromScreen(r.Left,r.Top,0,0,new Size(w,hh));
            bmp.Save(path, ImageFormat.Png);
        }
    }
    public static void Drag(IntPtr h, int dx, int dy) {
        RECT r; GetWindowRect(h, out r);
        int x=r.Left+(r.Right-r.Left)-110;
        int y=r.Top+30;
        SetForegroundWindow(h);
        System.Threading.Thread.Sleep(200);
        SetCursorPos(x,y);
        mouse_event(0x0002,0,0,0,UIntPtr.Zero);
        System.Threading.Thread.Sleep(100);
        for(int i=1;i<=8;i++){ SetCursorPos(x+dx*i/8, y+dy*i/8); System.Threading.Thread.Sleep(30); }
        mouse_event(0x0004,0,0,0,UIntPtr.Zero);
        System.Threading.Thread.Sleep(250);
    }
    public static void Click(IntPtr h, int relX, int relY) {
        RECT r; GetWindowRect(h, out r);
        SetForegroundWindow(h);
        System.Threading.Thread.Sleep(150);
        SetCursorPos(r.Left+relX, r.Top+relY);
        mouse_event(0x0002,0,0,0,UIntPtr.Zero);
        System.Threading.Thread.Sleep(80);
        mouse_event(0x0004,0,0,0,UIntPtr.Zero);
        System.Threading.Thread.Sleep(300);
    }
}
"@ -ReferencedAssemblies System.Drawing

[P0Win]::SetProcessDPIAware() | Out-Null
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
$log = Join-Path $OutDir "interaction.log"
Start-Sleep -Milliseconds 3000

$wins = [P0Win]::Windows($p.Id)
"windows-at-1.2s=$($wins.Count)" | Set-Content -Encoding UTF8 $log
foreach($h in $wins){ Add-Content -Encoding UTF8 $log "win $h title='$([P0Win]::Title($h))' rect=$([P0Win]::Rect($h))" }
$main = $wins | Where-Object { [P0Win]::Title($_) -like '*Glass Probe*' } | Select-Object -First 1
$child = $wins | Where-Object { [P0Win]::Title($_) -like '*Child*' } | Select-Object -First 1
if(-not $main){ $main = $wins | Select-Object -First 1 }
[P0Win]::Capture($main, (Join-Path $OutDir "probe-main.png")) | Out-Null
    if($child){
    [P0Win]::Capture($child, (Join-Path $OutDir "probe-child-before.png")) | Out-Null
    $before = [P0Win]::Rect($child)
    # 第一次点击激活窗口，第二次拖动触发 startSystemMove。
    [P0Win]::Click($child, 350, 30)
    Start-Sleep -Milliseconds 200
    [P0Win]::Drag($child, 70, 40)
    $after = [P0Win]::Rect($child)
    Add-Content -Encoding UTF8 $log "drag-before=$before"
    Add-Content -Encoding UTF8 $log "drag-after=$after"
    [P0Win]::Capture($child, (Join-Path $OutDir "probe-child-after.png")) | Out-Null
    # 关闭按钮位于标题栏右侧；用真实鼠标点击验证玻璃层没有拦截。
    $r = [P0Win]::Rect($child)
    [P0Win]::Click($child, 545, 30)
    Start-Sleep -Milliseconds 500
    $still = [P0Win]::Windows($p.Id) | Where-Object { $_ -eq $child }
    if($still) { Add-Content -Encoding UTF8 $log "close-button=window-still-visible" }
    else { Add-Content -Encoding UTF8 $log "close-button=closed-window" }
}
Start-Sleep -Milliseconds 1500
$wins2 = [P0Win]::Windows($p.Id)
Add-Content -Encoding UTF8 $log "windows-at-2.4s=$($wins2.Count)"
foreach($h in $wins2){ Add-Content -Encoding UTF8 $log "win2 $h title='$([P0Win]::Title($h))' rect=$([P0Win]::Rect($h))" }
$dialog = $wins2 | Where-Object { [P0Win]::Title($_) -like '*Dialog*' } | Select-Object -First 1
if($dialog){
    [P0Win]::Capture($dialog, (Join-Path $OutDir "probe-dialog.png")) | Out-Null
    Add-Content -Encoding UTF8 $log "dialog-captured=$([P0Win]::Rect($dialog))"
} else {
    [P0Win]::Capture($main, (Join-Path $OutDir "probe-dialog-overlay.png")) | Out-Null
    Add-Content -Encoding UTF8 $log "dialog-not-found; captured main overlay at $([P0Win]::Rect($main))"
}
$p.WaitForExit(10000) | Out-Null
Add-Content -Encoding UTF8 $log "exit=$($p.ExitCode)"
$stderr = $p.StandardError.ReadToEnd()
Add-Content -Encoding UTF8 $log "--- qml stderr ---"
Add-Content -Encoding UTF8 $log $stderr
Get-Content -Encoding UTF8 $log
