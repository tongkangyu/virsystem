param(
    [string]$Dir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
function Compare-Images($aName, $bName) {
    $a = [System.Drawing.Bitmap]::FromFile((Join-Path $Dir $aName))
    $b = [System.Drawing.Bitmap]::FromFile((Join-Path $Dir $bName))
    try {
        if ($a.Width -ne $b.Width -or $a.Height -ne $b.Height) {
            return "$aName vs $bName sizeChanged=$($a.Width)x$($a.Height) -> $($b.Width)x$($b.Height)"
        }
        $different = 0
        for ($y = 0; $y -lt $a.Height; $y++) {
            for ($x = 0; $x -lt $a.Width; $x++) {
                if ($a.GetPixel($x, $y).ToArgb() -ne $b.GetPixel($x, $y).ToArgb()) { $different++ }
            }
        }
        return "$aName vs $bName changedPixels=$different total=$($a.Width * $a.Height)"
    } finally {
        $a.Dispose(); $b.Dispose()
    }
}
$lines = @()
$lines += Compare-Images "refresh-before.png" "refresh-after-theme.png"
$lines += Compare-Images "refresh-after-theme.png" "refresh-after-height.png"
$lines += Compare-Images "refresh-after-height.png" "refresh-after-width.png"
$lines += Compare-Images "refresh-dialog.png" "refresh-dialog-reopen.png"
$lines | Set-Content -Encoding UTF8 (Join-Path $Dir "refresh-check.log")
Get-Content -Encoding UTF8 (Join-Path $Dir "refresh-check.log")
