param(
    [string]$Exe = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build\Debug\appvirsystem.exe",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run",
    [string]$Out = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\baseline\01-main-full.png"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public class P0Full {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static void Capture(IntPtr h, string path) {
    RECT r; GetWindowRect(h, out r);
    int w=r.Right-r.Left, hh=r.Bottom-r.Top;
    using(var bmp=new Bitmap(w,hh)) using(var g=Graphics.FromImage(bmp)) {
      IntPtr hdc=g.GetHdc(); PrintWindow(h,hdc,2); g.ReleaseHdc(hdc);
      bmp.Save(path, ImageFormat.Png);
    }
  }
}
"@ -ReferencedAssemblies System.Drawing
[P0Full]::SetProcessDPIAware() | Out-Null
$env:PATH="C:\Qt\6.9.3\msvc2022_64\bin;$env:PATH"
Get-Process appvirsystem -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$psi=New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName=$Exe; $psi.WorkingDirectory=$WorkDir; $psi.UseShellExecute=$false
$p=[System.Diagnostics.Process]::Start($psi)
Start-Sleep -Seconds 3
$h=[IntPtr]$p.MainWindowHandle
[P0Full]::SetWindowPos($h,[IntPtr]::Zero,0,0,1600,1100,0x0040) | Out-Null
Start-Sleep -Seconds 1
[P0Full]::Capture($h,$Out)
Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue
Get-Item $Out | Select-Object FullName,Length
