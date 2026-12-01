param(
    [string]$Exe = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase1-build\Debug\appvirsystem.exe",
    [string]$WorkDir = "",
    [string]$OutDir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-preview\formal",
    [string]$QtBin = "C:\Qt\6.9.3\msvc2022_64\bin"
)
$ErrorActionPreference = "Stop"
if (-not (Test-Path $Exe)) { throw "Executable not found: $Exe" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$env:PATH = "$QtBin;$env:PATH"
$env:QT_FORCE_STDERR_LOGGING = "1"

$projectDisk = "C:\Users\19370\Desktop\cache\virsystem\disk.img"
$hashBefore = (Get-FileHash $projectDisk -Algorithm SHA256).Hash
$log = [System.Collections.Generic.List[string]]::new()
$p = $null
$probe = $null
$exitCode = 0
$normalDir = $null
$probeDir = $null
$runRoot = $null
$ownedRunRoot = $false
$appPid = 0
$probePid = 0

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public class P1Auto {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern IntPtr SetActiveWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern void SwitchToThisWindow(IntPtr h, bool altTab);
  [DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(uint pid);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] public static extern IntPtr GetWindowThreadProcessId(IntPtr h, IntPtr pid);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
  [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
  [DllImport("user32.dll", SetLastError=true)] public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public struct POINT { public int X, Y; }
  [StructLayout(LayoutKind.Sequential)]
  public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Explicit, Size=40)]
  public struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KEYBDINPUT ki; }
  public const uint INPUT_KEYBOARD = 1;
  public const uint KEYEVENTF_UNICODE = 0x0004;
  public const uint KEYEVENTF_KEYUP = 0x0002;
  public static void TypeText(string text) {
    foreach (char ch in text) {
      INPUT down = new INPUT();
      down.type = INPUT_KEYBOARD;
      down.ki.wVk = 0; down.ki.wScan = ch; down.ki.dwFlags = KEYEVENTF_UNICODE;
      INPUT up = new INPUT();
      up.type = INPUT_KEYBOARD;
      up.ki.wVk = 0; up.ki.wScan = ch; up.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
      SendInput(2, new INPUT[] { down, up }, Marshal.SizeOf(typeof(INPUT)));
    }
  }
  public static void PressVirtualKey(ushort vk) {
    INPUT down = new INPUT();
    down.type = INPUT_KEYBOARD;
    down.ki.wVk = vk; down.ki.wScan = 0; down.ki.dwFlags = 0;
    INPUT up = new INPUT();
    up.type = INPUT_KEYBOARD;
    up.ki.wVk = vk; up.ki.wScan = 0; up.ki.dwFlags = KEYEVENTF_KEYUP;
    SendInput(2, new INPUT[] { down, up }, Marshal.SizeOf(typeof(INPUT)));
  }
  public const uint GA_ROOT = 2;
  public const uint LEFTDOWN = 0x0002;
  public const uint LEFTUP = 0x0004;
  public static IntPtr FindWindow(uint pid, int minW, int maxW) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p; GetWindowThreadProcessId(h,out p); if(p==pid && IsWindowVisible(h)){ RECT r; GetWindowRect(h,out r); int w=r.Right-r.Left; if(w>minW && w<maxW) found=h; } return true; }, IntPtr.Zero);
    return found;
  }
  public static bool Capture(IntPtr h, string path) {
    RECT r; if (!GetWindowRect(h,out r)) return false;
    int w=r.Right-r.Left, hh=r.Bottom-r.Top;
    if (w <= 0 || hh <= 0) return false;
    using(var bmp=new Bitmap(w,hh)) using(var g=Graphics.FromImage(bmp)) {
      IntPtr hdc=g.GetHdc(); bool ok=PrintWindow(h,hdc,2); g.ReleaseHdc(hdc);
      bmp.Save(path, ImageFormat.Png); return ok;
    }
  }
  public static void ForceForeground(IntPtr h) {
    AllowSetForegroundWindow(0xFFFFFFFF);
    uint currentTid = GetCurrentThreadId();
    IntPtr fg = GetForegroundWindow();
    uint fgPid = 0;
    uint fgTid = fg == IntPtr.Zero ? 0 : GetWindowThreadProcessId(fg, out fgPid);
    uint targetPid = 0;
    uint targetTid = GetWindowThreadProcessId(h, out targetPid);
    bool attachFg = fgTid != 0 && AttachThreadInput(currentTid, fgTid, true);
    bool attachTarget = targetTid != 0 && AttachThreadInput(currentTid, targetTid, true);
    try {
      keybd_event(0x12, 0, 0, UIntPtr.Zero);
      keybd_event(0x12, 0, 0x0002, UIntPtr.Zero);
      ShowWindow(h, 9);
      BringWindowToTop(h);
      SetActiveWindow(h);
      SetForegroundWindow(h);
      SwitchToThisWindow(h, true);
    } finally {
      if (attachFg) AttachThreadInput(currentTid, fgTid, false);
      if (attachTarget) AttachThreadInput(currentTid, targetTid, false);
    }
  }
  public static bool HitTest(IntPtr h, int x, int y) {
    POINT p; p.X=x; p.Y=y;
    IntPtr hit = WindowFromPoint(p);
    if (hit == IntPtr.Zero) return false;
    return GetAncestor(hit, GA_ROOT) == h;
  }
  public static void Drag(IntPtr h, int startX, int startY, int dx, int dy) {
    SetCursorPos(startX, startY);
    mouse_event(LEFTDOWN, 0, 0, 0, UIntPtr.Zero);
    try {
      for (int i=1; i<=5; ++i) {
        SetCursorPos(startX + dx*i/5, startY + dy*i/5);
        System.Threading.Thread.Sleep(40);
      }
    } finally {
      mouse_event(LEFTUP, 0, 0, 0, UIntPtr.Zero);
    }
  }
  public static void Click(IntPtr h, int x, int y) {
    SetCursorPos(x, y);
    mouse_event(LEFTDOWN, 0, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(80);
    mouse_event(LEFTUP, 0, 0, 0, UIntPtr.Zero);
  }
}
"@ -ReferencedAssemblies System.Drawing
[P1Auto]::SetProcessDPIAware() | Out-Null

function Assert([bool]$condition, [string]$message) {
    if (-not $condition) { throw $message }
}
function Get-WindowRect([IntPtr]$h) {
    $r = [P1Auto+RECT]::new()
    [P1Auto]::GetWindowRect($h, [ref]$r) | Out-Null
    return $r
}
function Find-Window([int]$minW, [int]$maxW) {
    return [P1Auto]::FindWindow([uint32]$script:activePid, $minW, $maxW)
}
function Find-AppWindow([double]$qmlWidth, [double]$scale) {
    $target = [int][Math]::Round($qmlWidth * $scale)
    return Find-Window ($target - 55) ($target + 55)
}
function All([IntPtr]$h) {
    for ($i = 0; $i -lt 15; ++$i) {
        try {
            return ([System.Windows.Automation.AutomationElement]::FromHandle($h)).FindAll(
                [System.Windows.Automation.TreeScope]::Descendants,
                [System.Windows.Automation.Condition]::TrueCondition)
        } catch {
            Start-Sleep -Milliseconds 200
        }
    }
    throw "UIA FindAll failed for HWND $h"
}
function ById([IntPtr]$h, [string]$id) {
    foreach ($e in (All $h)) { if ($e.Current.AutomationId -like "*$id") { return $e } }
    return $null
}
function ByName([IntPtr]$h, [string]$type, [string]$name) {
    foreach ($e in (All $h)) {
        if ($e.Current.ControlType.ProgrammaticName -eq $type -and $e.Current.Name -eq $name) { return $e }
    }
    return $null
}
function Invoke-Element($element) {
    Assert ($null -ne $element) "Element not found"
    $element.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    Start-Sleep -Milliseconds 450
}
function HasItem([IntPtr]$h, [string]$name) {
    foreach ($e in (All $h)) {
        if ($e.Current.ControlType.ProgrammaticName -eq 'ControlType.ListItem' -and $e.Current.Name -eq $name) { return $true }
    }
    return $false
}
function HasDialog([IntPtr]$h) { return (ById $h "nameInput") -ne $null }
function Get-Value([IntPtr]$h, [string]$id) {
    $e = ById $h $id
    Assert ($null -ne $e) "Value element not found: $id"
    return $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value
}
function Set-Value([IntPtr]$h, [string]$id, [string]$value) {
    $e = ById $h $id
    Assert ($null -ne $e) "Value element not found: $id"
    $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($value)
    Start-Sleep -Milliseconds 250
}
function Get-Text([IntPtr]$h, [string]$id) {
    $e = ById $h $id
    Assert ($null -ne $e) "Text element not found: $id"
    return $e.Current.Name
}
function Force-Foreground([IntPtr]$h) {
    [P1Auto]::ForceForeground($h)
    Start-Sleep -Milliseconds 350
}
function Require-Keyboard([IntPtr]$h) {
    $fg = [IntPtr]::Zero
    $fgPid = [uint32]0
    for ($i = 0; $i -lt 6; ++$i) {
        Force-Foreground $h
        Start-Sleep -Milliseconds 200
        $fg = [P1Auto]::GetForegroundWindow()
        $fgPid = [uint32]0
        if ($fg -ne [IntPtr]::Zero) { [P1Auto]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null }
        if ($fgPid -eq $script:activePid) { break }
        Start-Sleep -Milliseconds 150
    }
    $fgRoot = if ($fg -eq [IntPtr]::Zero) { [IntPtr]::Zero } else { [P1Auto]::GetAncestor($fg, [uint32]2) }
    $log.Add("keyboardTarget=$h foreground=$fg root=$fgRoot fgPid=$fgPid")
    Assert ($fgPid -eq $script:activePid) "Foreground process id mismatch"
    $focused = [System.Windows.Automation.AutomationElement]::FocusedElement
    Assert ($null -ne $focused) "No focused element"
    Assert ($focused.Current.AutomationId -like "*nameInput") ("Focused element is not nameInput: " + $focused.Current.AutomationId)
}
function Type-Text([string]$text) {
    [P1Auto]::TypeText($text)
    Start-Sleep -Milliseconds 300
}
function Press-Key([int]$vk) {
    [P1Auto]::PressVirtualKey([uint16]$vk)
    Start-Sleep -Milliseconds 300
}
function Open-Dialog([IntPtr]$h, [string]$which) {
    Invoke-Element (ById $h $which)
    Force-Foreground $h
    Start-Sleep -Milliseconds 650
    Assert (HasDialog $h) "Dialog did not open: $which"
}
function Navigate-Usr([IntPtr]$h) {
    $usr = ByName $h 'ControlType.Button' 'usr'
    Assert ($null -ne $usr) "usr navigation button not found"
    Invoke-Element $usr
    Start-Sleep -Milliseconds 600
}
function Toggle-Option([IntPtr]$h, [string]$suffix) {
    Invoke-Element (ById $h "appearance")
    Assert ($null -ne (ById $h $suffix)) "Option not found: $suffix"
    Invoke-Element (ById $h $suffix)
    Start-Sleep -Milliseconds 500
}
function Read-LogText([string]$path) {
    if (-not (Test-Path $path)) { return "" }
    for ($i = 0; $i -lt 5; ++$i) {
        try {
            $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
            $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)
            try { return $reader.ReadToEnd() } finally { $reader.Dispose(); $stream.Dispose() }
        } catch {
            Start-Sleep -Milliseconds 80
        }
    }
    return ""
}
function Get-LogOffset([string]$path) {
    return (Read-LogText $path).Length
}
function Wait-NewLog([string]$path, [string]$pattern, [long]$offset, [int]$timeoutMs = 3000) {
    $deadline = (Get-Date).AddMilliseconds($timeoutMs)
    while ((Get-Date) -lt $deadline) {
        $text = Read-LogText $path
        if ($text.Length -gt $offset) {
            $tail = $text.Substring([int]$offset)
            if ($tail -match $pattern) { return $true }
        }
        Start-Sleep -Milliseconds 100
    }
    return $false
}
function Capture-Checked([IntPtr]$h, [string]$name) {
    $path = Join-Path $OutDir $name
    $rect = Get-WindowRect $h
    $w = $rect.Right - $rect.Left
    $hh = $rect.Bottom - $rect.Top
    Assert ($w -gt 200 -and $hh -gt 150) "Window too small for capture: $name"
    Assert ([P1Auto]::Capture($h, $path)) "PrintWindow failed: $name"
    Assert (Test-Path $path) "Capture missing: $name"
    $bmp = [System.Drawing.Bitmap]::FromFile($path)
    try {
        Assert ($bmp.Width -eq $w -and $bmp.Height -eq $hh) "Capture size mismatch: $name"
        $sum = 0.0; $sum2 = 0.0; $count = 0
        for ($x = 3; $x -lt $bmp.Width; $x += 17) {
            for ($y = 3; $y -lt $bmp.Height; $y += 17) {
                $c = $bmp.GetPixel($x, $y)
                $v = ($c.R + $c.G + $c.B) / 3.0
                $sum += $v; $sum2 += $v * $v; ++$count
            }
        }
        $variance = ($sum2 / $count) - [Math]::Pow($sum / $count, 2)
        Assert ($variance -gt 15) "Capture looks blank: $name variance=$variance"
    } finally { $bmp.Dispose() }
    $log.Add("capture=$name size=${w}x${hh}")
}
function Capture-Screenshot([IntPtr]$h, [string]$name) {
    Capture-Checked $h $name
}
function Open-App([IntPtr]$main, [string]$id, [double]$qmlWidth, [double]$scale) {
    $button = ById $main ("app-" + $id)
    Assert ($null -ne $button) "App button not found: app-$id"
    Invoke-Element $button
    Start-Sleep -Milliseconds 1200
    $h = Find-AppWindow $qmlWidth $scale
    Assert ($h -ne [IntPtr]::Zero) "App window not found: $id"
    return $h
}
function Click-CloseButton([IntPtr]$h) {
    $log.Add("clickClose=$h")
    for ($attempt = 0; $attempt -lt 3; ++$attempt) {
        $button = $null
        for ($i = 0; $i -lt 10 -and $null -eq $button; ++$i) {
            $button = ById $h "closeWindow"
            if ($null -eq $button) { Start-Sleep -Milliseconds 250 }
        }
        Assert ($null -ne $button) "Close button not found"
        $r = $button.Current.BoundingRectangle
        Assert ($r.Width -gt 5 -and $r.Height -gt 5) "Close button has no bounds"
        $x = [int]($r.X + $r.Width / 2)
        $y = [int]($r.Y + $r.Height / 2)
        Force-Foreground $h
        Assert ([P1Auto]::HitTest($h, $x, $y)) "Close button point does not hit target window"
        [P1Auto]::Click($h, $x, $y)
        Start-Sleep -Milliseconds 450
        if (-not [P1Auto]::IsWindowVisible($h)) { return }
        Start-Sleep -Milliseconds 250
    }
    Assert (-not [P1Auto]::IsWindowVisible($h)) "Window did not close after retries"
}
function Drag-Window([IntPtr]$h, [double]$scale, [int]$dx, [int]$dy) {
    Force-Foreground $h
    $r = Get-WindowRect $h
    $x = [int]($r.Left + 200 * $scale)
    $y = [int]($r.Top + 20 * $scale)
    Assert ([P1Auto]::HitTest($h, $x, $y)) "Titlebar drag point does not hit target window"
    [P1Auto]::Drag($h, $x, $y, $dx, $dy)
    Start-Sleep -Milliseconds 500
    $r2 = Get-WindowRect $h
    Assert (($r2.Left - $r.Left) -ge 15 -and ($r2.Left - $r.Left) -le ($dx + 40)) "Window did not move horizontally"
    Assert (($r2.Top - $r.Top) -ge 10 -and ($r2.Top - $r.Top) -le ($dy + 40)) "Window did not move vertically"
    $log.Add("drag=$h from=$($r.Left),$($r.Top) to=$($r2.Left),$($r2.Top)")
}
function Stop-OwnProcess($proc) {
    if ($null -eq $proc) { return $true }
    try {
        $proc.Refresh()
        if (-not $proc.HasExited) {
            $proc.Kill()
            $null = $proc.WaitForExit(10000)
        }
        $proc.Refresh()
        return $proc.HasExited
    } catch {
        return $false
    }
}
function Remove-OwnedDir([string]$dir, $proc) {
    if ([string]::IsNullOrWhiteSpace($dir) -or -not (Test-Path $dir)) { return $true }
    if ($null -ne $proc) {
        try { $proc.Refresh(); if (-not $proc.HasExited) { return $false } } catch { return $false }
    }
    try {
        Remove-Item $dir -Recurse -Force -ErrorAction Stop
        return -not (Test-Path $dir)
    } catch { return $false }
}
function Contrast-Ratio([string]$a, [string]$b) {
    function L([string]$hex) {
        $hex = $hex.TrimStart('#')
        $r = [Convert]::ToInt32($hex.Substring(0,2),16) / 255.0
        $g = [Convert]::ToInt32($hex.Substring(2,2),16) / 255.0
        $b = [Convert]::ToInt32($hex.Substring(4,2),16) / 255.0
        $f = { param($c) if ($c -le 0.03928) { $c / 12.92 } else { [Math]::Pow((($c + 0.055) / 1.055), 2.4) } }
        return 0.2126 * (& $f $r) + 0.7152 * (& $f $g) + 0.0722 * (& $f $b)
    }
    $l1 = L $a; $l2 = L $b
    return ([Math]::Max($l1,$l2) + 0.05) / ([Math]::Min($l1,$l2) + 0.05)
}
function Check-Contrast([string]$name, [string]$fg, [string]$bg, [double]$min) {
    $ratio = Contrast-Ratio $fg $bg
    $script:contrastLines.Add(("{0,-34} {1,6:N2}  min={2}" -f $name, $ratio, $min))
    Assert ($ratio -ge $min) "Contrast failed: $name ratio=$ratio min=$min"
}
function Pixel([System.Drawing.Bitmap]$bmp, [int]$x, [int]$y) {
    $c = $bmp.GetPixel($x, $y)
    return @([int]$c.R, [int]$c.G, [int]$c.B, [int]$c.A)
}
function Near([int[]]$c, [int]$r, [int]$g, [int]$b, [int]$tol = 8) {
    return ([Math]::Abs($c[0]-$r) -le $tol -and [Math]::Abs($c[1]-$g) -le $tol -and [Math]::Abs($c[2]-$b) -le $tol)
}
function Scan-Edge([string]$path, [string]$edge, [int]$skip, [int]$minAlpha = 250) {
    $bmp = [System.Drawing.Bitmap]::FromFile($path)
    try {
        $w = $bmp.Width; $hh = $bmp.Height
        $bad = 0
        if ($edge -eq "top") {
            for ($x = $skip; $x -lt $w - $skip; ++$x) { if ($bmp.GetPixel($x,0).A -lt $minAlpha) { ++$bad } }
        } elseif ($edge -eq "bottom") {
            for ($x = $skip; $x -lt $w - $skip; ++$x) { if ($bmp.GetPixel($x,$hh-1).A -lt $minAlpha) { ++$bad } }
        } elseif ($edge -eq "left") {
            for ($y = $skip; $y -lt $hh - $skip; ++$y) { if ($bmp.GetPixel(0,$y).A -lt $minAlpha) { ++$bad } }
        } elseif ($edge -eq "right") {
            for ($y = $skip; $y -lt $hh - $skip; ++$y) { if ($bmp.GetPixel($w-1,$y).A -lt $minAlpha) { ++$bad } }
        }
        Assert ($bad -eq 0) "Alpha seam on $path edge=$edge bad=$bad"
    } finally { $bmp.Dispose() }
}
function Check-Point([string]$path, [int]$x, [int]$y, [int]$r, [int]$g, [int]$b, [int]$tol = 8) {
    $bmp = [System.Drawing.Bitmap]::FromFile($path)
    try {
        $c = Pixel $bmp $x $y
        Assert ($c[3] -eq 255) "Point alpha not opaque: $path ($x,$y) alpha=$($c[3])"
        Assert (Near $c $r $g $b $tol) ("Point color mismatch: $path ($x,$y) got=" + ($c -join ","))
    } finally { $bmp.Dispose() }
}
function Check-Point-Mixed([string]$path, [int]$x, [int]$y, [int]$r1, [int]$g1, [int]$b1, [int]$r2, [int]$g2, [int]$b2) {
    $bmp = [System.Drawing.Bitmap]::FromFile($path)
    try {
        $c = Pixel $bmp $x $y
        Assert ($c[3] -eq 255) "Mixed point alpha not opaque: $path ($x,$y)"
        $near1 = Near $c $r1 $g1 $b1 8
        $near2 = Near $c $r2 $g2 $b2 8
        Assert (-not $near1 -and -not $near2) "Boundary point did not blur: $path ($x,$y) got=$($c -join ',')"
    } finally { $bmp.Dispose() }
}
function ScaledPoint([System.Drawing.Bitmap]$bmp, [double]$x, [double]$y) {
    return @([int][Math]::Round($x * $bmp.Width / 100.0), [int][Math]::Round($y * $bmp.Height / 100.0))
}

$contrastLines = [System.Collections.Generic.List[string]]::new()

try {
    $parent = if ([string]::IsNullOrWhiteSpace($WorkDir)) { $env:TEMP } else { $WorkDir }
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    $runRoot = Join-Path $parent ("virsystem-phase1-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force -Path $runRoot, (Join-Path $runRoot "normal"), (Join-Path $runRoot "probe") | Out-Null
    $ownedRunRoot = $true
    $normalDir = Join-Path $runRoot "normal"
    $probeDir = Join-Path $runRoot "probe"
    $log.Add("workDirParent=$parent")
    $log.Add("ownedRunRoot=$runRoot")

    # U1.4 contrast pairs, grouped by actual use.
    Check-Contrast "light ink/canvas" "#1b1b1b" "#f3f3f3" 4.5
    Check-Contrast "light muted/canvas" "#646464" "#f3f3f3" 4.5
    Check-Contrast "light ink/panel" "#1b1b1b" "#fafafa" 4.5
    Check-Contrast "light muted/panel" "#646464" "#fafafa" 4.5
    Check-Contrast "light ink/surface" "#1b1b1b" "#ffffff" 4.5
    Check-Contrast "light muted/surface" "#646464" "#ffffff" 4.5
    Check-Contrast "light ink/dialog" "#1b1b1b" "#fafafa" 4.5
    Check-Contrast "light muted/dialog" "#646464" "#fafafa" 4.5
    Check-Contrast "light ink/header" "#1b1b1b" "#f3f3f3" 4.5
    Check-Contrast "light selection text" "#1b1b1b" "#eaf3fc" 4.5
    Check-Contrast "light success/dialog" "#146c3f" "#fafafa" 4.5
    Check-Contrast "light danger/dialog" "#a11a12" "#fafafa" 4.5
    Check-Contrast "light white/accentFill" "#ffffff" "#0067c0" 4.5
    Check-Contrast "light focus/canvas" "#0067c0" "#f3f3f3" 3.0
    Check-Contrast "light focus/panel" "#0067c0" "#fafafa" 3.0
    Check-Contrast "light focus/surface" "#0067c0" "#ffffff" 3.0
    Check-Contrast "light focus/dialog" "#0067c0" "#fafafa" 3.0
    Check-Contrast "light focus/header" "#0067c0" "#f3f3f3" 3.0
    Check-Contrast "light focus/accentFill" "#ffffff" "#0067c0" 3.0
    Check-Contrast "light focus/danger" "#ffffff" "#c42b1c" 3.0
    Check-Contrast "dark ink/canvas" "#f2f2f2" "#181818" 4.5
    Check-Contrast "dark muted/canvas" "#b8b8b8" "#181818" 4.5
    Check-Contrast "dark ink/panel" "#f2f2f2" "#202020" 4.5
    Check-Contrast "dark muted/panel" "#b8b8b8" "#202020" 4.5
    Check-Contrast "dark ink/surface" "#f2f2f2" "#242424" 4.5
    Check-Contrast "dark muted/surface" "#b8b8b8" "#242424" 4.5
    Check-Contrast "dark ink/dialog" "#f2f2f2" "#2d2d2d" 4.5
    Check-Contrast "dark muted/dialog" "#b8b8b8" "#2d2d2d" 4.5
    Check-Contrast "dark ink/header" "#f2f2f2" "#171717" 4.5
    Check-Contrast "dark selection text" "#ffffff" "#363636" 4.5
    Check-Contrast "dark success/dialog" "#6ccb8f" "#2d2d2d" 4.5
    Check-Contrast "dark danger/dialog" "#ff8a80" "#2d2d2d" 4.5
    Check-Contrast "dark focus/canvas" "#7fd4ff" "#181818" 3.0
    Check-Contrast "dark focus/panel" "#7fd4ff" "#202020" 3.0
    Check-Contrast "dark focus/surface" "#7fd4ff" "#242424" 3.0
    Check-Contrast "dark focus/dialog" "#7fd4ff" "#2d2d2d" 3.0
    Check-Contrast "dark focus/header" "#7fd4ff" "#171717" 3.0
    $contrastLines | Set-Content -Encoding UTF8 (Join-Path $OutDir "contrast.log")

    # Normal run: screenshots, keyboard, creation, drag/close/reopen.
    $normalErr = Join-Path $OutDir "run-err.log"
    $normalOut = Join-Path $OutDir "run-out.log"
    $p = Start-Process -FilePath $Exe -WorkingDirectory $normalDir -PassThru `
        -RedirectStandardError $normalErr -RedirectStandardOutput $normalOut
    $script:activePid = $p.Id
    $appPid = $p.Id
    $main = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $main -eq [IntPtr]::Zero; ++$i) {
        Start-Sleep -Milliseconds 250
        $proc = Get-Process -Id $p.Id -ErrorAction SilentlyContinue
        if ($proc) { $main = [IntPtr]$proc.MainWindowHandle }
    }
    Assert ($main -ne [IntPtr]::Zero) "Main window not found"
    Start-Sleep -Seconds 2
    $dpi = [P1Auto]::GetDpiForWindow($main)
    $scale = if ($dpi -gt 0) { $dpi / 96.0 } else { 1.0 }
    $log.Add("dpi=$dpi scale=$scale")

    $fm = Open-App $main "file-manager" 1040 $scale
    $calc = Open-App $main "calculator" 460 $scale
    $cpu = Open-App $main "cpu-control" 720 $scale
    $disk = Open-App $main "disk-scheduler" 820 $scale
    Navigate-Usr $fm
    Start-Sleep -Seconds 1

    Capture-Screenshot $main "01-main-light.png"
    Capture-Screenshot $fm "02-file-manager-light.png"
    Capture-Screenshot $calc "03-calculator-light.png"
    Capture-Screenshot $cpu "04-cpu-light.png"
    Capture-Screenshot $disk "05-disk-light.png"

    $toggle = ById $main "themeToggle"
    $offset = Get-LogOffset $normalErr
    Invoke-Element $toggle
    Start-Sleep -Seconds 2
    Assert (Wait-NewLog $normalErr "APP_THEME_DARK=true colorScheme=2" $offset 3000) "Theme did not switch dark"
    Capture-Screenshot $main "06-main-dark.png"
    Capture-Screenshot $fm "07-file-manager-dark.png"
    Capture-Screenshot $calc "08-calculator-dark.png"
    Capture-Screenshot $cpu "09-cpu-dark.png"
    Capture-Screenshot $disk "10-disk-dark.png"
    $offset = Get-LogOffset $normalErr
    Invoke-Element $toggle
    Start-Sleep -Seconds 2
    Assert (Wait-NewLog $normalErr "APP_THEME_DARK=false colorScheme=1" $offset 3000) "Theme did not restore light"

    # File-manager light sample: glass on/off and dialog.
    Capture-Screenshot $fm "sample-file-manager-glass.png"
    Open-Dialog $fm "newFile"
    Start-Sleep -Milliseconds 700
    Capture-Screenshot $fm "sample-dialog-glass.png"
    $dialogSerial = Get-LogOffset $normalErr
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 600
    Assert (-not (HasDialog $fm)) "Escape did not close dialog"
    Assert (Wait-NewLog $normalErr "FM_DIALOG_GLASS active=false loaded=false" $dialogSerial 3000) "Dialog glass did not unload"

    # Keyboard: normal enter and escape paths.
    Open-Dialog $fm "newFile"
    Require-Keyboard $fm
    Type-Text "n1.t"
    $nameValue = Get-Value $fm "nameInput"
    Assert ($nameValue -eq "n1.t") ("Typing did not replace name selection, got=" + $nameValue)
    Require-Keyboard $fm
    Press-Key 0x0D
    Start-Sleep -Milliseconds 900
    Assert (-not (HasDialog $fm)) "Enter did not close dialog"
    Assert (HasItem $fm "n1.t") "Enter did not create n1.t"
    $log.Add("keyboard.normal.type=n1.t")
    $log.Add("keyboard.normal.enterCreated=true")

    Open-Dialog $fm "newFile"
    Require-Keyboard $fm
    Type-Text "n2.t"
    $nameValue = Get-Value $fm "nameInput"
    Assert ($nameValue -eq "n2.t") ("Typing did not replace name selection (escape group), got=" + $nameValue)
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 700
    Assert (-not (HasDialog $fm)) "Escape did not close reopened dialog"
    Assert (-not (HasItem $fm "n2.t")) "Escape unexpectedly created n2.t"
    $log.Add("keyboard.normal.escapeClosed=true")
    $log.Add("keyboard.normal.escapeNoCreate=true")

    # Glass off: file manager and main header fallback.
    Toggle-Option $fm "glassOption"
    Start-Sleep -Milliseconds 700
    Capture-Screenshot $fm "sample-file-manager-solid.png"
    Capture-Screenshot $main "11-main-glass-off.png"
    Toggle-Option $fm "glassOption"
    Start-Sleep -Milliseconds 700
    Toggle-Option $fm "glassOption"
    Open-Dialog $fm "newFile"
    Start-Sleep -Milliseconds 700
    Capture-Screenshot $fm "sample-dialog-solid.png"
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 500
    Toggle-Option $fm "glassOption"
    Start-Sleep -Milliseconds 700

    # Appearance menu evidence.
    Invoke-Element (ById $fm "appearance")
    Start-Sleep -Milliseconds 500
    Capture-Screenshot $fm "12-appearance-menu.png"
    Press-Key 0x1B
    Start-Sleep -Milliseconds 400

    # Reduce motion path, including keyboard and reload.
    Toggle-Option $fm "motionOption"
    Open-Dialog $fm "newFile"
    Require-Keyboard $fm
    Type-Text "r1.t"
    $nameValue = Get-Value $fm "nameInput"
    Assert ($nameValue -eq "r1.t") ("Typing failed with reduce motion, got=" + $nameValue)
    Require-Keyboard $fm
    Press-Key 0x0D
    Start-Sleep -Milliseconds 800
    Assert (HasItem $fm "r1.t") "Reduce motion Enter did not create r1.t"
    $log.Add("keyboard.reduceMotion.type=r1.t")
    $log.Add("keyboard.reduceMotion.enterCreated=true")
    Open-Dialog $fm "newFile"
    Require-Keyboard $fm
    Type-Text "r2.t"
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 600
    Assert (-not (HasDialog $fm)) "Reduce motion Escape did not close dialog"
    Assert (-not (HasItem $fm "r2.t")) "Reduce motion Escape unexpectedly created r2.t"
    $log.Add("keyboard.reduceMotion.escapeClosed=true")
    $log.Add("keyboard.reduceMotion.escapeNoCreate=true")
    Open-Dialog $fm "newFile"
    Start-Sleep -Milliseconds 500
    Capture-Screenshot $fm "13-create-dialog-reduce-motion.png"
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 500
    Toggle-Option $fm "motionOption"

    # Directory creation.
    Open-Dialog $fm "newFolder"
    Require-Keyboard $fm
    Type-Text "d1"
    $nameValue = Get-Value $fm "nameInput"
    Assert ($nameValue -eq "d1") ("Directory typing failed, got=" + $nameValue)
    Require-Keyboard $fm
    Press-Key 0x0D
    Start-Sleep -Milliseconds 800
    Assert (HasItem $fm "d1") "Directory d1 was not created"
    $log.Add("keyboard.directory.type=d1")
    $log.Add("keyboard.directory.enterCreated=true")

    # Minimum business regression.
    $main = [IntPtr](Get-Process -Id $p.Id).MainWindowHandle
    $calc = Find-AppWindow 460 $scale
    $cpu = Find-AppWindow 720 $scale
    $disk = Find-AppWindow 820 $scale
    Assert ($calc -ne [IntPtr]::Zero -and $cpu -ne [IntPtr]::Zero -and $disk -ne [IntPtr]::Zero) "Regression target window missing"
    Invoke-Element (ById $main "startPause")
    Start-Sleep -Seconds 1
    Set-Value $calc "calculatorExpression" "2+2"
    Invoke-Element (ById $calc "calculatorSubmit")
    Start-Sleep -Seconds 5
    $calcResult = Get-Text $calc "calculatorResult"
    Assert ($calcResult.Trim() -eq "4") "Calculator result mismatch: $calcResult"
    $log.Add("regression.calculatorResult=$calcResult")
    $clockBefore = Get-Text $main "systemClock"
    Invoke-Element (ById $cpu "stepButton")
    Start-Sleep -Milliseconds 800
    $clockAfter = Get-Text $main "systemClock"
    Assert ($clockBefore -ne $clockAfter) "CPU step did not advance system clock"
    $log.Add("regression.cpuClock=$clockBefore->$clockAfter")
    Invoke-Element (ById $disk "runDisk")
    Start-Sleep -Milliseconds 1200
    $diskStatus = Get-Text $disk "diskRunStatus"
    Assert ($diskStatus -match "已完成") "Disk run status not updated: $diskStatus"
    $log.Add("regression.diskStatus=$diskStatus")

    # Dark dialog screenshot.
    Invoke-Element $toggle
    Start-Sleep -Seconds 2
    Open-Dialog $fm "newFile"
    Start-Sleep -Milliseconds 700
    Capture-Screenshot $fm "14-create-dialog-dark.png"
    Require-Keyboard $fm
    Press-Key 0x1B
    Start-Sleep -Milliseconds 600
    Invoke-Element $toggle
    Start-Sleep -Seconds 2

    # Close/reopen file manager.
    $offset = Get-LogOffset $normalErr
    Click-CloseButton $fm
    Assert ((Find-Window 1250 1350) -eq [IntPtr]::Zero) "File manager still visible after close"
    Assert (Wait-NewLog $normalErr "FM_TITLE_GLASS active=false loaded=false" $offset 3000) "File manager glass did not unload"
    $offset = Get-LogOffset $normalErr
    $fm = Open-App $main "file-manager" 1040 $scale
    Start-Sleep -Seconds 1
    Navigate-Usr $fm
    Start-Sleep -Milliseconds 700
    [P1Auto]::SetCursorPos(10, 10) | Out-Null
    Start-Sleep -Milliseconds 600
    Capture-Screenshot $fm "15-window-reopened.png"
    Assert (Wait-NewLog $normalErr "FM_TITLE_GLASS active=true loaded=true" $offset 3000) "File manager glass did not reload"

    # Four real drag/close/reopen checks (FM, calculator, CPU, disk).
    $targets = @(
        @("file-manager", 1040, "FM_TITLE_GLASS"),
        @("calculator", 460, "WINDOW_GLASS calculator"),
        @("cpu-control", 720, "WINDOW_GLASS cpu"),
        @("disk-scheduler", 820, "WINDOW_GLASS disk")
    )
    foreach ($t in $targets) {
        $id = $t[0]; $qmlW = [double]$t[1]; $tag = $t[2]
        $h = Find-AppWindow $qmlW $scale
        Assert ($h -ne [IntPtr]::Zero) "Target window missing before drag: $id"
        Drag-Window $h $scale 40 30
        $offset = Get-LogOffset $normalErr
        Click-CloseButton $h
        Assert ((Find-AppWindow $qmlW $scale) -eq [IntPtr]::Zero) "Target still visible after close: $id"
        Assert (Wait-NewLog $normalErr ($tag + " active=false loaded=false") $offset 3000) "Glass did not unload after close: $id"
        $offset = Get-LogOffset $normalErr
        $h2 = Open-App $main $id $qmlW $scale
        Assert ($h2 -ne [IntPtr]::Zero) "Target did not reopen: $id"
        Start-Sleep -Seconds 1
        Assert (Wait-NewLog $normalErr ($tag + " active=true loaded=true") $offset 3000) "Glass did not reload: $id"
        $log.Add("dragCloseReopen=$id")
    }

    $log.Add("projectDiskBefore=$hashBefore")
    $normalHash = (Get-FileHash $projectDisk -Algorithm SHA256).Hash
    $log.Add("projectDiskAfterNormal=$normalHash")
    Assert ($normalHash -eq $hashBefore) "Project disk.img changed during normal run"
    Assert (Stop-OwnProcess $p) "Normal process did not exit"
    $log.Add("normalProcessCleaned=$($p.HasExited)")
    if (-not (Remove-OwnedDir $normalDir $p)) { throw "Normal run directory cleanup failed" }
    $log.Add("normalDirRemoved=$(-not (Test-Path $normalDir))")

    # Probe run: glass geometry, blur on/off, refresh, motion, QML alpha captures.
    $probeErr = Join-Path $OutDir "probe-err.log"
    $probeOut = Join-Path $OutDir "probe-out.log"
    $probeArgs = @("--glass-probe", "--motion-probe", ("--capture-dir=" + $OutDir))
    $probe = Start-Process -FilePath $Exe -WorkingDirectory $probeDir -ArgumentList $probeArgs -PassThru `
        -RedirectStandardError $probeErr -RedirectStandardOutput $probeOut
    $script:activePid = $probe.Id
    $probePid = $probe.Id
    $pmain = [IntPtr]::Zero
    for ($i = 0; $i -lt 40 -and $pmain -eq [IntPtr]::Zero; ++$i) {
        Start-Sleep -Milliseconds 250
        $pproc = Get-Process -Id $probe.Id -ErrorAction SilentlyContinue
        if ($pproc) { $pmain = [IntPtr]$pproc.MainWindowHandle }
    }
    Assert ($pmain -ne [IntPtr]::Zero) "Probe main window not found"
    Start-Sleep -Seconds 2
    $pfm = Open-App $pmain "file-manager" 1040 $scale
    $pcalc = Open-App $pmain "calculator" 460 $scale
    $pcpu = Open-App $pmain "cpu-control" 720 $scale
    $pdisk = Open-App $pmain "disk-scheduler" 820 $scale
    Navigate-Usr $pfm
    Start-Sleep -Seconds 3

    Open-Dialog $pfm "newFile"
    Start-Sleep -Seconds 2
    Press-Key 0x1B
    Start-Sleep -Milliseconds 700
    Toggle-Option $pfm "motionOption"
    Open-Dialog $pfm "newFile"
    Start-Sleep -Seconds 2
    Press-Key 0x1B
    Start-Sleep -Milliseconds 700
    Toggle-Option $pfm "motionOption"
    Start-Sleep -Seconds 3

    Assert (Wait-NewLog $probeErr "GLASS_PROBE_NONE active=false" 0 3000) "Glass no-intersection probe did not stay inactive"
    Assert (Wait-NewLog $probeErr "GLASS_PROBE_EDGE active=false" 0 3000) "Glass edge-outside probe did not stay inactive"
    Assert (Wait-NewLog $probeErr "GLASS_PROBE_PARTIAL active=true" 0 3000) "Glass partial probe did not activate"
    Assert (Wait-NewLog $probeErr "sourceW=62 sourceOffsetX=12 drawX=-12" 0 3000) "Glass partial clipping mismatch"
    Assert (Wait-NewLog $probeErr "GLASS_PROBE_SAVED glass-probe-blur-on.png" 0 4000) "Blur-on grab missing"
    Assert (Wait-NewLog $probeErr "GLASS_PROBE_SAVED glass-probe-blur-off.png" 0 4000) "Blur-off grab missing"
    Assert (Wait-NewLog $probeErr "GLASS_PROBE_SAVED glass-probe-refresh-after.png" 0 4000) "Refresh grab missing"
    Assert (Wait-NewLog $probeErr "FM_MOTION_SAMPLES mode=normal" 0 4000) "Normal motion samples missing"
    Assert (Wait-NewLog $probeErr "FM_MOTION_SAMPLES mode=reduce" 0 4000) "Reduce motion samples missing"
    foreach ($edge in @("edge-main-header.png","edge-file-manager-titlebar.png","edge-file-surface.png","edge-dialog-glass.png","edge-calculator.png","edge-cpu.png","edge-disk.png")) {
        Assert (Wait-NewLog $probeErr ("CAPTURE_SAVED " + $edge) 0 5000) "QML alpha capture missing: $edge"
        $path = Join-Path $OutDir $edge
        Assert (Test-Path $path) "QML alpha capture file missing: $edge"
        $bmp = [System.Drawing.Bitmap]::FromFile($path)
        try { Assert ($bmp.Width -gt 50 -and $bmp.Height -gt 20) "QML alpha capture invalid: $edge" ; $log.Add("probeImage=$edge size=$($bmp.Width)x$($bmp.Height)") } finally { $bmp.Dispose() }
    }
    $log.Add("probe.assertions=true")

    $normalText = Read-LogText $normalErr
    $probeText = Read-LogText $probeErr
    $normalMotion = [regex]::Matches($probeText, "FM_MOTION_SAMPLES mode=normal count=(\d+) min=([0-9.]+) max=([0-9.]+) last=([0-9.]+)")
    $reduceMotion = [regex]::Matches($probeText, "FM_MOTION_SAMPLES mode=reduce count=(\d+) min=([0-9.]+) max=([0-9.]+) last=([0-9.]+)")
    Assert ($normalMotion.Count -ge 1) "Normal motion sample count missing"
    Assert ($reduceMotion.Count -ge 1) "Reduce motion sample count missing"
    $nm = $normalMotion[$normalMotion.Count - 1]
    Assert ([double]$nm.Groups[3].Value -gt [double]$nm.Groups[2].Value + 0.001) "Normal motion has no span"
    Assert ([Math]::Abs([double]$nm.Groups[4].Value - 1.0) -lt 0.02) "Normal motion did not settle at 1"
    $rm = $reduceMotion[$reduceMotion.Count - 1]
    Assert (([double]$rm.Groups[3].Value - [double]$rm.Groups[2].Value) -le 0.0001) "Reduce motion still animates"
    $log.Add("motion.normal min=$($nm.Groups[2].Value) max=$($nm.Groups[3].Value) last=$($nm.Groups[4].Value)")
    $log.Add("motion.reduce min=$($rm.Groups[2].Value) max=$($rm.Groups[3].Value) last=$($rm.Groups[4].Value)")

    $bmpOn = [System.Drawing.Bitmap]::FromFile((Join-Path $OutDir "glass-probe-blur-on.png"))
    try {
        $p10 = ScaledPoint $bmpOn 10 50; $p20 = ScaledPoint $bmpOn 22 50
        $p30 = ScaledPoint $bmpOn 28 50; $p40 = ScaledPoint $bmpOn 40 50
        $p75 = ScaledPoint $bmpOn 75 50
        Check-Point (Join-Path $OutDir "glass-probe-blur-on.png") $p10[0] $p10[1] 34 85 170 8
        Check-Point (Join-Path $OutDir "glass-probe-blur-on.png") $p40[0] $p40[1] 204 85 0 8
        Check-Point-Mixed (Join-Path $OutDir "glass-probe-blur-on.png") $p20[0] $p20[1] 34 85 170 204 85 0
        Check-Point-Mixed (Join-Path $OutDir "glass-probe-blur-on.png") $p30[0] $p30[1] 34 85 170 204 85 0
        Check-Point (Join-Path $OutDir "glass-probe-blur-on.png") $p75[0] $p75[1] 255 0 255 8
    } finally { $bmpOn.Dispose() }
    $bmpOff = [System.Drawing.Bitmap]::FromFile((Join-Path $OutDir "glass-probe-blur-off.png"))
    try {
        $p20 = ScaledPoint $bmpOff 22 50; $p30 = ScaledPoint $bmpOff 28 50
        Check-Point (Join-Path $OutDir "glass-probe-blur-off.png") $p20[0] $p20[1] 34 85 170 8
        Check-Point (Join-Path $OutDir "glass-probe-blur-off.png") $p30[0] $p30[1] 204 85 0 8
    } finally { $bmpOff.Dispose() }
    $bmpAfter = [System.Drawing.Bitmap]::FromFile((Join-Path $OutDir "glass-probe-refresh-after.png"))
    try {
        $p10 = ScaledPoint $bmpAfter 10 50; $p40 = ScaledPoint $bmpAfter 40 50
        Check-Point (Join-Path $OutDir "glass-probe-refresh-after.png") $p10[0] $p10[1] 17 119 68 8
        Check-Point (Join-Path $OutDir "glass-probe-refresh-after.png") $p40[0] $p40[1] 187 17 102 8
    } finally { $bmpAfter.Dispose() }

    $dialogPath = Join-Path $OutDir "edge-dialog-glass.png"
    foreach ($pnt in @(@(0,0),@(-1,0),@(0,-1),@(-1,-1))) {
        $bmp = [System.Drawing.Bitmap]::FromFile($dialogPath)
        try {
            $x = if ($pnt[0] -lt 0) { $bmp.Width-1 } else { 0 }
            $y = if ($pnt[1] -lt 0) { $bmp.Height-1 } else { 0 }
            Assert (($bmp.GetPixel($x,$y).A -eq 0)) "Dialog corner is not transparent: $x,$y"
        } finally { $bmp.Dispose() }
    }
    $bmp = [System.Drawing.Bitmap]::FromFile($dialogPath)
    try { $skip = [int][Math]::Ceiling(8 * $scale) + 2 } finally { $bmp.Dispose() }
    foreach ($edge in @("top","bottom","left","right")) { Scan-Edge $dialogPath $edge $skip 250 }
    $filePath = Join-Path $OutDir "edge-file-surface.png"
    $bmp = [System.Drawing.Bitmap]::FromFile($filePath)
    try {
        Assert (($bmp.GetPixel(0,0).A -eq 0)) "fileSurface top-left corner is not transparent"
        Assert (($bmp.GetPixel($bmp.Width-1,$bmp.Height-1).A -eq 0)) "fileSurface bottom-right corner is not transparent"
        Assert (($bmp.GetPixel($bmp.Width-1,0).A -eq 255)) "fileSurface top-right should be opaque"
        Assert (($bmp.GetPixel(0,$bmp.Height-1).A -eq 255)) "fileSurface bottom-left should be opaque"
    } finally { $bmp.Dispose() }
    $skip = [int][Math]::Ceiling(8 * $scale) + 2
    foreach ($edge in @("top","bottom","left","right")) { Scan-Edge $filePath $edge $skip 250 }
    foreach ($edge in @("edge-main-header.png","edge-file-manager-titlebar.png","edge-calculator.png","edge-cpu.png","edge-disk.png")) {
        $path = Join-Path $OutDir $edge
        $skip = if ($edge -eq "edge-main-header.png") { 4 } else { [int][Math]::Ceiling(8 * $scale) + 2 }
        foreach ($side in @("top","bottom","left","right")) { Scan-Edge $path $side $skip 250 }
    }
    $log.Add("alpha.edges=true")
    $log.Add("alpha.corners=true")

    $probeHash = (Get-FileHash $projectDisk -Algorithm SHA256).Hash
    $log.Add("projectDiskAfterProbe=$probeHash")
    Assert ($probeHash -eq $hashBefore) "Project disk.img changed during probe run"
    Assert (Stop-OwnProcess $probe) "Probe process did not exit"
    $log.Add("probeProcessCleaned=$($probe.HasExited)")
    if (-not (Remove-OwnedDir $probeDir $probe)) { throw "Probe run directory cleanup failed" }
    $log.Add("probeDirRemoved=$(-not (Test-Path $probeDir))")
    if (-not (Remove-OwnedDir $runRoot $null)) { throw "Run root cleanup failed" }
    $log.Add("runRootRemoved=$(-not (Test-Path $runRoot))")
    $log.Add("projectDiskUnchanged=$($probeHash -eq $hashBefore)")
    $log.Add("normalLogBytes=$($normalText.Length)")
    $log.Add("probeLogBytes=$($probeText.Length)")
} catch {
    $exitCode = 1
    $log.Add("FAILED=$($_.Exception.Message)")
} finally {
    $cleanNormal = Stop-OwnProcess $p
    $cleanProbe = Stop-OwnProcess $probe
    if (-not $cleanNormal) { $exitCode = 1; $log.Add("normalProcessCleanupFailed=true") }
    if (-not $cleanProbe) { $exitCode = 1; $log.Add("probeProcessCleanupFailed=true") }
    if ($null -ne $p) { $log.Add("processCleaned=$cleanNormal") }
    if ($null -ne $probe) { $log.Add("probeProcessCleaned=$cleanProbe") }

    if ($normalDir -and (Test-Path $normalDir)) {
        if ($cleanNormal -and (Remove-OwnedDir $normalDir $null)) { $log.Add("normalDirRemoved=true") }
        else { $exitCode = 1; $log.Add("normalDirRemoved=false") }
    }
    if ($probeDir -and (Test-Path $probeDir)) {
        if ($cleanProbe -and (Remove-OwnedDir $probeDir $null)) { $log.Add("probeDirRemoved=true") }
        else { $exitCode = 1; $log.Add("probeDirRemoved=false") }
    }
    if ($runRoot -and (Test-Path $runRoot)) {
        if ($cleanNormal -and $cleanProbe -and (Remove-OwnedDir $runRoot $null)) { $log.Add("runRootRemoved=true") }
        else { $log.Add("runRootRetained=$runRoot"); $exitCode = 1 }
    }

    if (Test-Path (Join-Path $OutDir "run-err.log")) {
        Get-Content (Join-Path $OutDir "run-err.log") -Encoding UTF8 | ForEach-Object { $log.Add($_) }
    }
    if (Test-Path (Join-Path $OutDir "probe-err.log")) {
        Get-Content (Join-Path $OutDir "probe-err.log") -Encoding UTF8 | ForEach-Object { $log.Add($_) }
    }
    $log.Add("exitCode=$exitCode")
    $log | Set-Content -Encoding UTF8 (Join-Path $OutDir "run.log")
    if ($exitCode -ne 0) {
        $log | ForEach-Object { Write-Output $_ }
        exit $exitCode
    }
    Get-Content (Join-Path $OutDir "run.log") -Encoding UTF8
}

