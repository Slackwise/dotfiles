$ErrorActionPreference = "Stop"
$workspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$wslRepo = Join-Path $PSScriptRoot "wsl"
$additionalImages = @(
    (Join-Path $workspace "guix-wsl2-x86_64.tar.gz"),
    (Join-Path $PSScriptRoot "guix-wsl2-x86_64.tar.gz"),
    (Join-Path $env:TEMP "guix-wsl2-production-stock.tar.gz"),
    (Join-Path $env:TEMP "guix-wsl2-production-personal.tar.gz")
)
foreach ($directory in @($env:TEMP, $workspace, $PSScriptRoot, $wslRepo)) {
    $additionalImages += Join-Path $directory "guix-slackwise-wsl2.tar.gz"
}
& (Join-Path $wslRepo "clean-wsl.ps1") -AdditionalImagePaths $additionalImages
