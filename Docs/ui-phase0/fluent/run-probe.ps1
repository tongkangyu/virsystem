param(
    [string]$QtBin = "C:\Qt\6.9.3\msvc2022_64\bin",
    [string]$FluentDir = ""
)

# U0.2 FluentWinUI3 gate driver.
# Starts qml.exe with stdout+stderr redirected to run.log, captures window images,
# drives a real mouse drag on the frameless child, clicks its close button and
# records the qml.exe exit code.

$ErrorActionPreference = "Stop"
if (-not $FluentDir) { $FluentDir = $PSScriptRoot }
$FluentDir = (Resolve-Path $FluentDir).Path
$QmlExe = Join-Path $QtBin "qml.exe"
$QmlFile = Join-Path $FluentDir "FluentProbe.qml"
$RunLog = Join-Path $FluentDir "run.log"
$DriverLog = Join-Path $FluentDir "driver.log"
$ShotDir = Join-Path $FluentDir "screenshots"

if (-not (Test-Path $QmlExe)) { throw "qml.exe not found: $QmlExe" }
if (-not (Test-Path $QmlFile)) { throw "probe QML not found: $QmlFile" }
New-Item -ItemType Directory -Force -Path $ShotDir | Out-Null
Remove-Item $RunLog -ErrorAction SilentlyContinue
Remove-Item $DriverLog -ErrorAction SilentlyContinue
Get-ChildItem $ShotDir -Filter *.png -ErrorAction SilentlyContinue | Remove-Item -Force

function Write-DriverLog([string]$Message) {
    $line = "[{0:HH:mm:ss.fff}] {1}" -f (Get-Date), $Message
    Add-Content -Path $DriverLog -Value $line -Encoding UTF8
    Write-Host $line
}

Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

public class FluentWin {
    public delegate bool EnumProc(IntPtr h, IntPtr l);

    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool attach);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }
    [DllImport("user32.dll", SetLastError = true)] public static extern uint SendInput(uint n, INPUT[] inputs, int size);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT {
        public uint type;
        public MOUSEINPUT mi;
    }

    const uint INPUT_MOUSE = 0;
    const uint MOUSEEVENTF_MOVE = 0x0001;
    const uint MOUSEEVENTF_LEFTDOWN = 0x0002;
    const uint MOUSEEVENTF_LEFTUP = 0x0004;
    const uint MOUSEEVENTF_ABSOLUTE = 0x8000;
    const uint MOUSEEVENTF_VIRTUALDESK = 0x4000;

    public static string Title(IntPtr h) {
        var s = new StringBuilder(512);
        GetWindowText(h, s, 512);
        return s.ToString();
    }

    public static IntPtr FindByTitle(string title) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, l) => {
            if (IsWindowVisible(h) && Title(h) == title) {
                found = h;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static uint Pid(IntPtr h) {
        uint p;
        GetWindowThreadProcessId(h, out p);
        return p;
    }

    public static string RectText(IntPtr h) {
        RECT r;
        GetWindowRect(h, out r);
        return (r.Right - r.Left) + "x" + (r.Bottom - r.Top)
            + " @ " + r.Left + "," + r.Top;
    }

    public static int[] Rect(IntPtr h) {
        RECT r;
        GetWindowRect(h, out r);
        return new int[] { r.Left, r.Top, r.Right, r.Bottom };
    }

    public static string Info(IntPtr h) {
        if (h == IntPtr.Zero) return "hwnd=0";
        uint pid;
        GetWindowThreadProcessId(h, out pid);
        return "hwnd=" + h + " pid=" + pid + " title=" + Title(h)
            + " rect=" + RectText(h);
    }

    public static string PointInfo(int x, int y) {
        POINT p;
        p.X = x;
        p.Y = y;
        return "at=" + x + "," + y + " hit=" + Info(WindowFromPoint(p));
    }

    public static string CursorText() {
        POINT p;
        GetCursorPos(out p);
        return p.X + "," + p.Y;
    }

    public static string MetricsText() {
        return "vx=" + GetSystemMetrics(76) + " vy=" + GetSystemMetrics(77)
            + " vw=" + GetSystemMetrics(78) + " vh=" + GetSystemMetrics(79);
    }

    public static void BringToTop(IntPtr h) {
        SetWindowPos(h, IntPtr.Zero, 0, 0, 0, 0, 0x0002 | 0x0001 | 0x0040);
    }

    public static void MakeTopMost(IntPtr h) {
        SetWindowPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x0002 | 0x0001 | 0x0040);
    }

    public static void ClearTopMost(IntPtr h) {
        SetWindowPos(h, new IntPtr(-2), 0, 0, 0, 0, 0x0002 | 0x0001);
    }

    public static bool Activate(IntPtr h) {
        IntPtr fg = GetForegroundWindow();
        uint fgPid;
        uint fgThread = GetWindowThreadProcessId(fg, out fgPid);
        uint myThread = GetCurrentThreadId();
        bool attached = false;
        if (fgThread != myThread)
            attached = AttachThreadInput(myThread, fgThread, true);
        bool ok = SetForegroundWindow(h);
        if (attached)
            AttachThreadInput(myThread, fgThread, false);
        return ok;
    }

    public static bool Capture(IntPtr h, string path) {
        RECT r;
        GetWindowRect(h, out r);
        int w = r.Right - r.Left;
        int hh = r.Bottom - r.Top;
        if (w <= 0 || hh <= 0) return false;
        using (var bmp = new Bitmap(w, hh))
        using (var g = Graphics.FromImage(bmp)) {
            IntPtr hdc = g.GetHdc();
            bool ok = false;
            try { ok = PrintWindow(h, hdc, 2); }
            finally { g.ReleaseHdc(hdc); }
            if (!ok)
                g.CopyFromScreen(r.Left, r.Top, 0, 0, new Size(w, hh));
            bmp.Save(path, ImageFormat.Png);
            return true;
        }
    }

    static void SendMouse(uint flags, int x, int y) {
        int vx = GetSystemMetrics(76);
        int vy = GetSystemMetrics(77);
        int vw = GetSystemMetrics(78);
        int vh = GetSystemMetrics(79);
        var inputs = new INPUT[1];
        inputs[0].type = INPUT_MOUSE;
        inputs[0].mi.dx = (int)Math.Round((x - vx) * 65535.0 / Math.Max(1, vw - 1));
        inputs[0].mi.dy = (int)Math.Round((y - vy) * 65535.0 / Math.Max(1, vh - 1));
        inputs[0].mi.dwFlags = flags;
        SendInput(1, inputs, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void MouseMove(int x, int y) {
        SendMouse(MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK, x, y);
    }

    public static void MouseDown() {
        SendMouse(MOUSEEVENTF_LEFTDOWN, 0, 0);
    }

    public static void MouseUp() {
        SendMouse(MOUSEEVENTF_LEFTUP, 0, 0);
    }

    public static void Click(int x, int y) {
        MouseMove(x, y);
        System.Threading.Thread.Sleep(120);
        MouseDown();
        System.Threading.Thread.Sleep(90);
        MouseUp();
    }

    public static void Drag(int x1, int y1, int x2, int y2, int steps) {
        MouseMove(x1, y1);
        System.Threading.Thread.Sleep(150);
        MouseDown();
        System.Threading.Thread.Sleep(180);
        for (int i = 1; i <= steps; i++) {
            int x = x1 + (x2 - x1) * i / steps;
            int y = y1 + (y2 - y1) * i / steps;
            SendMouse(MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK, x, y);
            System.Threading.Thread.Sleep(45);
        }
        System.Threading.Thread.Sleep(150);
        MouseUp();
    }

    public static void DragViaSetCursor(int x1, int y1, int x2, int y2, int steps) {
        SetCursorPos(x1, y1);
        System.Threading.Thread.Sleep(150);
        MouseDown();
        System.Threading.Thread.Sleep(180);
        for (int i = 1; i <= steps; i++) {
            int x = x1 + (x2 - x1) * i / steps;
            int y = y1 + (y2 - y1) * i / steps;
            SetCursorPos(x, y);
            System.Threading.Thread.Sleep(45);
        }
        System.Threading.Thread.Sleep(150);
        MouseUp();
    }
}
"@ -ReferencedAssemblies System.Drawing

[FluentWin]::SetProcessDPIAware() | Out-Null

function Read-RunLog {
    if (Test-Path $RunLog) {
        try { return (Get-Content -Path $RunLog -Raw -ErrorAction Stop) } catch { return "" }
    }
    return ""
}

function Wait-LogMarker([string]$Pattern, [int]$TimeoutSeconds) {
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if ((Read-RunLog) -match $Pattern) {
            Write-DriverLog "marker seen: $Pattern"
            return $true
        }
        Start-Sleep -Milliseconds 200
    }
    Write-DriverLog "marker TIMEOUT: $Pattern"
    return $false
}

function Wait-WindowTitle([string]$Title, [int]$TimeoutSeconds) {
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $h = [FluentWin]::FindByTitle($Title)
        if ($h -ne [IntPtr]::Zero) { return $h }
        Start-Sleep -Milliseconds 150
    }
    return [IntPtr]::Zero
}

function Save-WindowShot([IntPtr]$Hwnd, [string]$FileName) {
    if ($Hwnd -eq [IntPtr]::Zero) {
        Write-DriverLog "CAPTURE FAIL $FileName reason=no window handle"
        return $false
    }
    $path = Join-Path $ShotDir $FileName
    try {
        $ok = [FluentWin]::Capture($Hwnd, $path)
    } catch {
        Write-DriverLog "CAPTURE FAIL $FileName error=$($_.Exception.Message)"
        return $false
    }
    if ($ok -and (Test-Path $path)) {
        $len = (Get-Item $path).Length
        Write-DriverLog "CAPTURE $FileName rect=$([FluentWin]::RectText($Hwnd)) bytes=$len"
        return $true
    }
    Write-DriverLog "CAPTURE FAIL $FileName"
    return $false
}

# Remove stale probe processes from previous attempts only.
Get-CimInstance Win32_Process -Filter "Name = 'qml.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like "*FluentProbe.qml*" } |
    ForEach-Object {
        Write-DriverLog "cleanup stale qml.exe pid=$($_.ProcessId)"
        Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    }

Write-DriverLog "QML=$QmlFile"
Write-DriverLog "QtBin=$QtBin"

# cmd.exe gives literal stdout+stderr redirection into run.log.
$inner = '"' + $QmlExe + '" "' + $QmlFile + '" > "' + $RunLog + '" 2>&1'
$arguments = '/d /s /c "' + $inner + '"'
$proc = Start-Process -FilePath $env:ComSpec -ArgumentList $arguments `
    -WorkingDirectory $FluentDir -PassThru -WindowStyle Hidden
Write-DriverLog "started cmd pid=$($proc.Id)"

$main = [IntPtr]::Zero
$qmlPid = 0
try {
    $main = Wait-WindowTitle "FluentWinUI3 Probe Main" 30
    if ($main -eq [IntPtr]::Zero) {
        Write-DriverLog "FAIL main window not found; cmdExited=$($proc.HasExited)"
        if (Test-Path $RunLog) { Write-DriverLog "run.log: $(Get-Content $RunLog -Raw)" }
        throw "Main probe window was not created (FluentWinUI3 import may have failed)."
    }
    $qmlPid = [FluentWin]::Pid($main)
    Write-DriverLog "main hwnd=$main pid=$qmlPid rect=$([FluentWin]::RectText($main))"

    if (Wait-LogMarker "PROBE_READY" 20) {
        Start-Sleep -Milliseconds 1600
        Save-WindowShot $main "01-main.png" | Out-Null
    }

    if (Wait-LogMarker "DIALOG_OPEN_ACCEPT" 20) {
        Start-Sleep -Milliseconds 450
        Save-WindowShot $main "02-dialog-accept.png" | Out-Null
    }
    if (Wait-LogMarker "DIALOG_ACCEPTED" 20) {
        Write-DriverLog "DIALOG_ACCEPTED observed in run.log"
    }

    if (Wait-LogMarker "DIALOG_OPEN_REJECT" 20) {
        Start-Sleep -Milliseconds 450
        Save-WindowShot $main "03-dialog-reject.png" | Out-Null
    }
    if (Wait-LogMarker "DIALOG_REJECTED" 20) {
        Write-DriverLog "DIALOG_REJECTED observed in run.log"
    }

    $child = [IntPtr]::Zero
    if (Wait-LogMarker "CHILD_WINDOW_OPENED" 20) {
        $child = Wait-WindowTitle "Fluent Probe Child (Frameless)" 8
        if ($child -eq [IntPtr]::Zero) {
            Write-DriverLog "CHILD FAIL window not found after CHILD_WINDOW_OPENED"
        } else {
            Write-DriverLog "CHILD_INFO $([FluentWin]::Info($child))"
            Write-DriverLog "SCREEN_METRICS $([FluentWin]::MetricsText())"
            [FluentWin]::MakeTopMost($child)
            Start-Sleep -Milliseconds 600
            Save-WindowShot $child "04-child-window.png" | Out-Null

            $before = [FluentWin]::Rect($child)
            Write-DriverLog "CHILD_RECT_BEFORE=$($before -join ',')"
            $activateOk = [FluentWin]::Activate($child)
            Start-Sleep -Milliseconds 400
            Write-DriverLog "CHILD_ACTIVATE ok=$activateOk foreground=$([FluentWin]::Info([FluentWin]::GetForegroundWindow())) cursor=$([FluentWin]::CursorText())"

            $dpi = [FluentWin]::GetDpiForWindow($child)
            if ($dpi -le 0) { $dpi = 96 }
            $scale = $dpi / 96.0
            $titleY = $before[1] + [int](20 * $scale)

            # First click activates the window; it may be consumed by activation.
            # Wait long enough for the native move loop of that click to finish.
            [FluentWin]::Click([int](($before[0] + $before[2]) / 2), $titleY)
            Start-Sleep -Milliseconds 1200
            Write-DriverLog "AFTER_ACTIVATE_CLICK foreground=$([FluentWin]::Info([FluentWin]::GetForegroundWindow())) cursor=$([FluentWin]::CursorText())"

            $moved = $false
            $after = $before
            $lastMethod = ""
            $methods = @("SetCursor", "SendInput")
            for ($attempt = 0; $attempt -lt $methods.Count -and -not $moved; $attempt++) {
                $rect = [FluentWin]::Rect($child)
                $y = $rect[1] + [int](20 * $scale)
                $x = $rect[0] + [int](($rect[2] - $rect[0]) * 0.65)
                $endX = $x + [int](150 * $scale)
                $endY = $y + [int](100 * $scale)
                $method = $methods[$attempt]
                Write-DriverLog "DRAG_ATTEMPT n=$attempt method=$method from=$x,$y to=$endX,$endY scale=$scale hit=$([FluentWin]::PointInfo($x, $y))"
                [FluentWin]::MakeTopMost($child)
                Start-Sleep -Milliseconds 200
                if ($method -eq "SetCursor") {
                    [FluentWin]::DragViaSetCursor($x, $y, $endX, $endY, 12)
                } else {
                    [FluentWin]::Drag($x, $y, $endX, $endY, 12)
                }
                Start-Sleep -Milliseconds 800
                $rect2 = [FluentWin]::Rect($child)
                $dx = $rect2[0] - $rect[0]
                $dy = $rect2[1] - $rect[1]
                Write-DriverLog "DRAG_ATTEMPT_RESULT n=$attempt method=$method rect=$($rect2 -join ',') delta=$dx,$dy"
                if ([Math]::Abs($dx) + [Math]::Abs($dy) -ge 20) {
                    $moved = $true
                    $after = $rect2
                    $lastMethod = $method
                }
            }

            if ($moved) {
                Write-DriverLog "DRAG_RESULT PASS method=$lastMethod delta=$($after[0] - $before[0]),$($after[1] - $before[1])"
            } else {
                Write-DriverLog "DRAG_RESULT FAIL no drag attempt moved the window by at least 20px"
            }

            Save-WindowShot $child "05-child-after-drag.png" | Out-Null

            $closeX = $after[2] - [int](30 * $scale)
            $closeY = $after[1] + [int](20 * $scale)
            [FluentWin]::BringToTop($child)
            Start-Sleep -Milliseconds 250
            [FluentWin]::Activate($child) | Out-Null
            Start-Sleep -Milliseconds 250
            Write-DriverLog "CHILD_CLOSE_HIT $([FluentWin]::PointInfo($closeX, $closeY))"
            Write-DriverLog "CHILD_CLOSE_CLICK at=$closeX,$closeY logicalOffset=30x20 scale=$scale foreground=$([FluentWin]::Info([FluentWin]::GetForegroundWindow()))"
            [FluentWin]::Click($closeX, $closeY)
            Start-Sleep -Milliseconds 1200
            $childStill = [FluentWin]::FindByTitle("Fluent Probe Child (Frameless)")
            if ($childStill -eq [IntPtr]::Zero) {
                Write-DriverLog "CHILD_CLOSE_CLICK_RESULT PASS window no longer visible"
            } else {
                Write-DriverLog "CHILD_CLOSE_CLICK_RESULT FAIL window still visible; QML fallback should close it"
            }
        }
    }

    if (-not (Wait-LogMarker "CHILD_WINDOW_CLOSED" 25)) {
        Write-DriverLog "CHILD_WINDOW_CLOSED marker not seen"
    }
    if (Wait-LogMarker "PROBE_DONE" 20) {
        Write-DriverLog "PROBE_DONE observed in run.log"
    }

    if (-not $proc.WaitForExit(20000)) {
        Write-DriverLog "TIMEOUT waiting for qml.exe to exit; terminating pid=$qmlPid"
        if ($qmlPid -ne 0) { Stop-Process -Id $qmlPid -Force -ErrorAction SilentlyContinue }
        $proc.WaitForExit(5000) | Out-Null
    }
    $exitCode = $proc.ExitCode
    Write-DriverLog "QML_EXIT_CODE=$exitCode"
    Add-Content -Path $RunLog -Value ("=== QML_EXIT_CODE=$exitCode ===") -Encoding UTF8
} finally {
    if ($qmlPid -ne 0) {
        Get-Process -Id $qmlPid -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    Get-CimInstance Win32_Process -Filter "Name = 'qml.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -like "*FluentProbe.qml*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
}

$images = Get-ChildItem $ShotDir -Filter *.png -ErrorAction SilentlyContinue
Write-DriverLog "screenshots=$($images.Count) files=$($images.Name -join ',')"
if (Test-Path $RunLog) {
    $logText = Get-Content $RunLog -Raw
    $passCount = ([regex]::Matches($logText, "(?m)^(?:qml: )?PASS ")).Count
    $failCount = ([regex]::Matches($logText, "(?m)^(?:qml: )?FAIL ")).Count
    Write-DriverLog "PROBE_CHECK_SUMMARY pass=$passCount fail=$failCount"
}
Write-DriverLog "DRIVER_DONE"
