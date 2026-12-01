param(
    [string]$Exe = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build\Debug\appvirsystem.exe",
    [string]$Project = "C:\Users\19370\Desktop\cache\virsystem",
    [string]$WorkDir = "C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run",
    [string]$QtBin = "C:\Qt\6.9.3\msvc2022_64\bin"
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
$out = Join-Path $Project "Docs\ui-phase0\isolation"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$env:PATH = "$QtBin;$env:PATH"

$projectImage = Join-Path $Project "disk.img"
$before = (Get-FileHash $projectImage -Algorithm SHA256).Hash
$smoke = Start-Process -FilePath $Exe -ArgumentList "--smoke-test" -WorkingDirectory $WorkDir -Wait -PassThru
$after = (Get-FileHash $projectImage -Algorithm SHA256).Hash
$tempImage = Join-Path $WorkDir "disk.img"
$lines = @(
    "date=$(Get-Date -Format o)",
    "exe=$Exe",
    "workingDirectory=$WorkDir",
    "qt=$QtBin",
    "smokeExitCode=$($smoke.ExitCode)",
    "projectDiskBefore=$before",
    "projectDiskAfter=$after",
    "projectDiskUnchanged=$($before -eq $after)",
    "tempDiskExists=$(Test-Path $tempImage)",
    "tempDiskBytes=$(if(Test-Path $tempImage){(Get-Item $tempImage).Length}else{0})"
)
$lines | Set-Content -Encoding UTF8 (Join-Path $out "isolation.log")
Get-Content -Encoding UTF8 (Join-Path $out "isolation.log")
