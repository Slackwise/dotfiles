param(
    [string]$ImagePath = (Join-Path $env:TEMP "guix-wsl2-x86_64.tar.gz"),
    [string]$DistributionName = "GuixTest",
    [string]$InstallPath = ""
)

$ErrorActionPreference = "Stop"

if ($DistributionName -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
    throw "Invalid WSL distribution name: $DistributionName"
}
if (-not $InstallPath) {
    $InstallPath = Join-Path (Join-Path $env:LOCALAPPDATA "WSL") $DistributionName
}
if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    throw "Image not found: $ImagePath. Build the test image first."
}
if (Test-Path -LiteralPath $InstallPath) {
    throw "Install path already exists: $InstallPath"
}
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "WSL2 is required to import the test image."
}

$distributions = @(& wsl.exe --list --quiet)
if ($LASTEXITCODE -ne 0) {
    throw "Could not list WSL distributions (exit code $LASTEXITCODE)."
}
foreach ($distribution in $distributions) {
    if ($distribution.ToString().Replace("`0", "").Trim() -eq $DistributionName) {
        throw "WSL distribution already exists: $DistributionName"
    }
}

New-Item -ItemType Directory -Path $InstallPath -ErrorAction Stop | Out-Null
& wsl.exe --import $DistributionName $InstallPath $ImagePath --version 2
if ($LASTEXITCODE -ne 0) {
    throw "WSL import failed (exit code $LASTEXITCODE). Inspect $InstallPath before retrying."
}

Write-Host "Starting $DistributionName. Run passwd to set the guest password."
& wsl.exe -d $DistributionName
if ($LASTEXITCODE -ne 0) {
    throw "WSL startup failed (exit code $LASTEXITCODE). The imported distribution was retained."
}
