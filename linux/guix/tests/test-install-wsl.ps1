$ErrorActionPreference = "Stop"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-task-install-test-$([guid]::NewGuid().ToString('N'))"
$mockRepo = Join-Path $temp "wsl"
$script = Join-Path $temp "install-wsl.ps1"
$builder = Join-Path $mockRepo "build.ps1"
$installer = Join-Path $mockRepo "install.ps1"
$image = Join-Path $temp "image.tar.gz"
$global:choice = ""
$global:prompts = 0
$global:builds = 0
$global:installs = 0
$global:downloads = 0
$global:badChecksum = $false
$global:duplicateImage = $false
$global:raceImage = $false
$global:expectedImage = $image

function Read-Host {
    $global:prompts++
    return $global:choice
}
function Invoke-RestMethod {
    param($Uri, $Headers)
    if ($Uri -notlike "https://api.github.com/repos/Slackwise/guix-wsl2/releases/latest?*") {
        throw "Unexpected release URL: $Uri"
    }
    $assets = @(
        @{ name = "guix-wsl2-x86_64.tar.gz"; browser_download_url = "https://example.test/image" },
        @{ name = "SHA256SUMS"; browser_download_url = "https://example.test/checksums" }
    )
    if ($global:duplicateImage) { $assets += $assets[0] }
    return @{ tag_name = "v1.5.0"; assets = $assets }
}
function Invoke-WebRequest {
    param($Uri, $OutFile)
    $global:downloads++
    switch ($Uri) {
        "https://example.test/image" {
            [IO.File]::WriteAllText($OutFile, "downloaded image")
            if ($global:raceImage) { [IO.File]::WriteAllText($global:expectedImage, "concurrent image") }
        }
        "https://example.test/checksums" {
            $bytes = [Text.Encoding]::UTF8.GetBytes("downloaded image")
            $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
            if ($global:badChecksum) { $hash = "0" * 64 }
            [IO.File]::WriteAllText($OutFile, "$hash  guix-wsl2-x86_64.tar.gz`n")
        }
        default { throw "Unexpected download URL: $Uri" }
    }
}
function Assert-Fails([scriptblock]$Action, [string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected failure containing: $Expected"
}
function Assert-NoDownloadFiles {
    if (@(Get-ChildItem -LiteralPath $temp -Directory -Filter "guix-wsl-download-*").Count -ne 0) {
        throw "Temporary download files were not cleaned up."
    }
}

try {
    New-Item -ItemType Directory -Path $mockRepo | Out-Null
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) "install-wsl.ps1") -Destination $script
    @'
param([string]$ImageOutput)
$global:builds++
if ($ImageOutput -ne $global:expectedImage) { throw "Unexpected build image path." }
[IO.File]::WriteAllText($ImageOutput, "built image")
'@ | Set-Content -LiteralPath $builder
    @'
param([string]$ImagePath, [string]$DistributionName)
$global:installs++
if ($ImagePath -ne $global:expectedImage -or $DistributionName -ne "GuixTest" -or
    -not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) { throw "Unexpected install arguments." }
'@ | Set-Content -LiteralPath $installer

    [IO.File]::WriteAllText($image, "existing image")
    & $script -ImagePath $image -DistributionName "GuixTest"
    if ($global:prompts -ne 0 -or $global:builds -ne 0 -or $global:downloads -ne 0 -or
        $global:installs -ne 1 -or [IO.File]::ReadAllText($image) -ne "existing image") {
        throw "Existing image was not installed unchanged."
    }
    Remove-Item -LiteralPath $image

    $global:choice = "b"
    & $script -ImagePath $image -DistributionName "GuixTest"
    if ($global:builds -ne 1 -or $global:installs -ne 2 -or
        [IO.File]::ReadAllText($image) -ne "built image") { throw "Build selection failed." }
    Remove-Item -LiteralPath $image

    $global:choice = "d"
    & $script -ImagePath $image -DistributionName "GuixTest"
    if ($global:downloads -ne 2 -or $global:installs -ne 3 -or
        [IO.File]::ReadAllText($image) -ne "downloaded image") { throw "Download selection failed." }
    Assert-NoDownloadFiles
    Remove-Item -LiteralPath $image

    $global:choice = "c"
    & $script -ImagePath $image -DistributionName "GuixTest"
    if ((Test-Path -LiteralPath $image) -or $global:installs -ne 3 -or
        $global:builds -ne 1 -or $global:downloads -ne 2) { throw "Cancellation performed work." }

    $global:choice = "d"
    $global:badChecksum = $true
    Assert-Fails { & $script -ImagePath $image -DistributionName "GuixTest" } "checksum mismatch"
    if ((Test-Path -LiteralPath $image) -or $global:installs -ne 3) { throw "Invalid image was installed." }
    Assert-NoDownloadFiles

    $global:badChecksum = $false
    $global:raceImage = $true
    Assert-Fails { & $script -ImagePath $image -DistributionName "GuixTest" } "already exists"
    if ([IO.File]::ReadAllText($image) -ne "concurrent image" -or $global:installs -ne 3) {
        throw "An image created during download was overwritten or installed."
    }
    Assert-NoDownloadFiles
    Remove-Item -LiteralPath $image

    $global:raceImage = $false
    $global:duplicateImage = $true
    Assert-Fails { & $script -ImagePath $image -DistributionName "GuixTest" } "exactly one image"
    if ((Test-Path -LiteralPath $image) -or $global:installs -ne 3) { throw "Ambiguous release was installed." }

    $global:choice = "invalid"
    Assert-Fails { & $script -ImagePath $image -DistributionName "GuixTest" } "Choose B"
    Write-Host "Guix install task tests passed."
}
finally {
    foreach ($file in @($image, $installer, $builder, $script)) {
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
    }
    foreach ($dir in @($mockRepo, $temp)) {
        if ((Test-Path -LiteralPath $dir -PathType Container) -and
            @(Get-ChildItem -LiteralPath $dir -Force).Count -eq 0) { Remove-Item -LiteralPath $dir }
    }
}
