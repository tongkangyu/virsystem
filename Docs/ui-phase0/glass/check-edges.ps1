param(
    [string]$Dir = "C:\Users\19370\Desktop\cache\virsystem\Docs\ui-phase0\glass"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$images = @("header-glass.png", "child-glass.png", "header-fallback.png")
$lines = @()
foreach ($name in $images) {
    $path = Join-Path $Dir $name
    if (-not (Test-Path $path)) {
        $lines += "$name missing"
        continue
    }
    $bmp = [System.Drawing.Bitmap]::FromFile($path)
    try {
        $minA = 255; $maxA = 0; $transparent = 0; $samples = 0
        $bottom = $bmp.Height - 1
        for ($x = 0; $x -lt $bmp.Width; $x++) {
            foreach ($y in @(0, $bottom)) {
                $p = $bmp.GetPixel($x, $y); $a = $p.A
                if ($a -lt $minA) { $minA = $a }; if ($a -gt $maxA) { $maxA = $a }
                if ($a -lt 255) { $transparent++ }; $samples++
            }
        }
        $right = $bmp.Width - 1
        for ($y = 1; $y -lt $bmp.Height - 1; $y++) {
            foreach ($x in @(0, $right)) {
                $p = $bmp.GetPixel($x, $y); $a = $p.A
                if ($a -lt $minA) { $minA = $a }; if ($a -gt $maxA) { $maxA = $a }
                if ($a -lt 255) { $transparent++ }; $samples++
            }
        }
        $lines += "$name size=$($bmp.Width)x$($bmp.Height) edgeSamples=$samples minAlpha=$minA maxAlpha=$maxA nonOpaqueEdge=$transparent"
    } finally {
        $bmp.Dispose()
    }
}
$lines | Set-Content -Encoding UTF8 (Join-Path $Dir "edge-check.log")
Get-Content -Encoding UTF8 (Join-Path $Dir "edge-check.log")
