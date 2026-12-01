param(
    [string]$Qml = "C:\Qt\6.9.3\msvc2022_64\bin\qml.exe",
    [string]$Probe = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\FileManagerDialogProbe.qml",
    [string]$Module = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\runtime-module",
    [string]$Out = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass\fm-dialog-overlay.png",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public class P0FmCap {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static void Capture(IntPtr h, string path) {
    RECT r; GetWindowRect(h, out r); int w=r.Right-r.Left, hh=r.Bottom-r.Top;
    using(var bmp=new Bitmap(w,hh)) using(var g=Graphics.FromImage(bmp)) {
      IntPtr hdc=g.GetHdc(); PrintWindow(h,hdc,2); g.ReleaseHdc(hdc);
      bmp.Save(path, ImageFormat.Png);
    }
  }
}
"@ -ReferencedAssemblies System.Drawing
[P0FmCap]::SetProcessDPIAware() | Out-Null
$env:PATH="C:\Qt\6.9.3\msvc2022_64\bin;$env:PATH"
$psi=New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName=$Qml; $psi.Arguments="-I `"$Module`" `"$Probe`""; $psi.WorkingDirectory=$WorkDir; $psi.UseShellExecute=$false
$p=[System.Diagnostics.Process]::Start($psi)
Start-Sleep -Milliseconds 2500
$p.Refresh()
if ($p.MainWindowHandle -eq [IntPtr]::Zero) { throw "Main window not found" }
[P0FmCap]::Capture([IntPtr]$p.MainWindowHandle, $Out)
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
Get-Item $Out | Select-Object FullName,Length
