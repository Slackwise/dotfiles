param(
    [string]$ImagePath = (Join-Path $env:TEMP "guix-wsl2-x86_64.tar.gz"),
    [string]$DistributionName = "GuixTest",
    [string]$InstallPath = ""
)

& (Join-Path $PSScriptRoot "import-wsl.ps1") `
    -ImagePath $ImagePath `
    -DistributionName $DistributionName `
    -InstallPath $InstallPath
