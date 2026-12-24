param(
    [string]$Distro = "Ubuntu"
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "WSL is not available. Install WSL2 and a Linux distribution first."
}

$windowsSetupScript = Join-Path $PSScriptRoot "..\linux\guix\setup-wsl.sh"
$windowsSetupScript = [IO.Path]::GetFullPath($windowsSetupScript)
if (-not (Test-Path $windowsSetupScript)) {
    throw "Could not find Guix setup script: $windowsSetupScript"
}

$wslSetupScript = (& wsl.exe -d $Distro --exec wslpath -a $windowsSetupScript).Trim()
if ($LASTEXITCODE -ne 0) {
    throw "Could not access WSL distribution '$Distro'."
}

Write-Host "Configuring WSL systemd for '$Distro'..."
& wsl.exe -d $Distro -u root --exec bash $wslSetupScript --configure-only
if ($LASTEXITCODE -ne 0) {
    throw "Failed to configure WSL systemd."
}

Write-Host "Restarting WSL..."
& wsl.exe --shutdown
if ($LASTEXITCODE -ne 0) {
    throw "Failed to restart WSL."
}

Write-Host "Installing and configuring Guix..."
& wsl.exe -d $Distro --exec bash $wslSetupScript
if ($LASTEXITCODE -ne 0) {
    throw "Guix WSL setup failed."
}

Write-Host "Guix setup is complete in WSL distribution '$Distro'."
