param(
    [string]$Exe = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build\Debug\appvirsystem.exe",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run",
    [string]$OutDir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\baseline",
    [string]$QtBin = "C:\Qt\6.9.3\msvc2022_64\bin"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
$env:PATH = "$QtBin;$env:PATH"
Get-Process appvirsystem -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 500

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

public class Phase0Win {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static IntPtr[] VisibleWindows(int pid) {
        var list = new List<IntPtr>();
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h)) {
                RECT r; GetWindowRect(h, out r);
                if (r.Right - r.Left > 300 && r.Bottom - r.Top > 200)
                    list.Add(h);
            }
            return true;
        }, IntPtr.Zero);
        return list.ToArray();
    }

    public static string RectText(IntPtr h) {
        RECT r; GetWindowRect(h, out r);
        return (r.Right - r.Left) + "x" + (r.Bottom - r.Top) + " @ " + r.Left + "," + r.Top;
    }

    public static string Title(IntPtr h) {
        var s = new StringBuilder(256);
        GetWindowText(h, s, 256);
        return s.ToString();
    }

    public static void Capture(IntPtr h, string path) {
        RECT r; GetWindowRect(h, out r);
        int w = r.Right - r.Left, hh = r.Bottom - r.Top;
        using (var bmp = new Bitmap(w, hh))
        using (var g = Graphics.FromImage(bmp)) {
            IntPtr hdc = g.GetHdc();
            bool ok = PrintWindow(h, hdc, 2);
            g.ReleaseHdc(hdc);
            if (!ok) {
                g.CopyFromScreen(r.Left, r.Top, 0, 0, new Size(w, hh));
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }
}
"@ -ReferencedAssemblies System.Drawing

$psi = New-Object System.Diagnostics.ProcessStartInfo
[Phase0Win]::SetProcessDPIAware() | Out-Null
$psi.FileName = $Exe
$psi.WorkingDirectory = $WorkDir
$psi.UseShellExecute = $false
$p = [System.Diagnostics.Process]::Start($psi)
Start-Sleep -Seconds 3

$main = [IntPtr]$p.MainWindowHandle
if ($main -eq [IntPtr]::Zero) { throw "Main window not found" }
[Phase0Win]::Capture($main, (Join-Path $OutDir "01-main.png"))
"main: handle=$main rect=$([Phase0Win]::RectText($main)) title=$([Phase0Win]::Title($main))"

function Get-AppButtons([IntPtr]$h) {
    $win = [System.Windows.Automation.AutomationElement]::FromHandle($h)
    $all = $win.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    $result = @()
    foreach ($e in $all) {
        if ($e.Current.AutomationId -like '*QML_37') { $result += $e }
    }
    return $result
}

$apps = Get-AppButtons $main
"app buttons: $($apps.Count)"
$names = @("02-file-manager.png", "03-calculator.png", "04-cpu-control.png", "05-disk-scheduler.png")
for ($i = 0; $i -lt 4; $i++) {
    $apps = Get-AppButtons $main
    if ($apps.Count -lt 4) { throw "App buttons not found before index $i" }
    $inv = $apps[$i].GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
    $inv.Invoke()
    Start-Sleep -Seconds 2
    $handles = [Phase0Win]::VisibleWindows($p.Id) | Where-Object { $_ -ne $main }
    if (-not $handles) { throw "Child window $i not found" }
    $child = $handles | Sort-Object { ([Phase0Win]::RectText($_)) } | Select-Object -Last 1
    [Phase0Win]::Capture($child, (Join-Path $OutDir $names[$i]))
    "child ${i}: handle=$child rect=$([Phase0Win]::RectText($child)) title=$([Phase0Win]::Title($child))"
    [Phase0Win]::PostMessage($child, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
    Start-Sleep -Milliseconds 1000
}
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
Get-ChildItem $OutDir | Select-Object Name, Length
