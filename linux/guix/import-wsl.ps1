param(
    [string]$ImagePath = "",
    [string]$DistributionName = "GuixTest",
    [string]$InstallPath = "",
    [ValidateSet("Existing", "Stock", "Personal", "VmStock")]
    [string]$Configuration = "Existing"
)

$ErrorActionPreference = "Stop"

if ($DistributionName -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') {
    throw "Invalid WSL distribution name: $DistributionName"
}
if (-not $InstallPath) {
    $InstallPath = Join-Path (Join-Path $env:LOCALAPPDATA "WSL") $DistributionName
}
if (-not $ImagePath) {
    $imageName = switch ($Configuration) {
        "Stock" { "guix-wsl2-production-stock.tar.gz" }
        "Personal" { "guix-wsl2-production-personal.tar.gz" }
        "VmStock" { "guix-wsl2-production-vm.tar.gz" }
        "Existing" { "guix-wsl2-x86_64.tar.gz" }
    }
    $ImagePath = Join-Path $env:TEMP $imageName
}
if ($Configuration -eq "Existing") {
    if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
        throw "Image not found: $ImagePath. Build the image first."
    }
} elseif (Test-Path -LiteralPath $ImagePath) {
    throw "Image output already exists: $ImagePath"
}
if (Test-Path -LiteralPath $InstallPath) {
    throw "Install path already exists: $InstallPath"
}
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "WSL2 is required to import the image."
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

switch ($Configuration) {
    "Stock" {
        & (Join-Path $PSScriptRoot "wsl\build.ps1") -ReleaseVersion "1.5.0" -ImageOutput $ImagePath
    }
    "Personal" {
        & (Join-Path $PSScriptRoot "setup-wsl.ps1") -ImageOutput $ImagePath
    }
    "VmStock" {
        & (Join-Path $PSScriptRoot "wsl\build-vm.ps1") -ImageOutput $ImagePath
    }
}
if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    throw "Image build did not produce: $ImagePath"
}

New-Item -ItemType Directory -Path $InstallPath -ErrorAction Stop | Out-Null
& wsl.exe --import $DistributionName $InstallPath $ImagePath --version 2
if ($LASTEXITCODE -ne 0) {
    throw "WSL import failed (exit code $LASTEXITCODE). Inspect $InstallPath before retrying."
}

Write-Host "Starting $DistributionName. Run passwd to set your account password."
& wsl.exe -d $DistributionName
if ($LASTEXITCODE -ne 0) {
    throw "WSL startup failed (exit code $LASTEXITCODE). The imported distribution was retained."
}
