$ErrorActionPreference = "Stop"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-clean-wrapper-test-$([guid]::NewGuid().ToString('N'))"
$workspace = Join-Path $temp "repo"
$guix = Join-Path $workspace "linux\guix"
$wsl = Join-Path $guix "wsl"
$wrapper = Join-Path $guix "clean-wsl.ps1"
$cleaner = Join-Path $wsl "clean-wsl.ps1"
$oldTemp = $env:TEMP
$global:cleanerPaths = @()

try {
    New-Item -ItemType Directory -Path $wsl -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) "clean-wsl.ps1") -Destination $wrapper
    @'
param([string[]]$AdditionalImagePaths)
$global:cleanerPaths = @($AdditionalImagePaths)
'@ | Set-Content -LiteralPath $cleaner
    $env:TEMP = $temp
    & $wrapper
    $expected = @(
        (Join-Path $workspace "guix-wsl2-x86_64.tar.gz"),
        (Join-Path $guix "guix-wsl2-x86_64.tar.gz"),
        (Join-Path $temp "guix-wsl2-production-stock.tar.gz"),
        (Join-Path $temp "guix-wsl2-production-personal.tar.gz"),
        (Join-Path $temp "guix-slackwise-wsl2.tar.gz"),
        (Join-Path $workspace "guix-slackwise-wsl2.tar.gz"),
        (Join-Path $guix "guix-slackwise-wsl2.tar.gz"),
        (Join-Path $wsl "guix-slackwise-wsl2.tar.gz")
    )
    if ($global:cleanerPaths.Count -ne $expected.Count) { throw "Unexpected cleanup path count." }
    foreach ($path in $expected) {
        if ($global:cleanerPaths -notcontains $path) { throw "Cleanup wrapper omitted $path." }
    }
    Write-Host "Dotfiles cleanup wrapper test passed."
}
finally {
    $env:TEMP = $oldTemp
    foreach ($file in @($cleaner, $wrapper)) {
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
    }
    foreach ($dir in @($wsl, $guix, (Join-Path $workspace "linux"), $workspace, $temp)) {
        if ((Test-Path -LiteralPath $dir -PathType Container) -and
            @(Get-ChildItem -LiteralPath $dir -Force).Count -eq 0) { Remove-Item -LiteralPath $dir }
    }
}
