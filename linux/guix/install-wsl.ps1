param(
    [Parameter(Mandatory = $true)]
    [string]$ImagePath,
    [string]$DistributionName = "Guix"
)

$ErrorActionPreference = "Stop"
$ImagePath = [IO.Path]::GetFullPath($ImagePath)
$builder = Join-Path $PSScriptRoot "wsl\build.ps1"
$installer = Join-Path $PSScriptRoot "wsl\install.ps1"

if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    if (Test-Path -LiteralPath $ImagePath) {
        throw "Image path already exists and is not a file: $ImagePath"
    }

    Write-Host "No local Guix WSL image was found at $ImagePath."
    $choice = Read-Host "Build a new image [B], download the latest release [D], or cancel [C]"
    switch ($choice.Trim().ToUpperInvariant()) {
        "B" {
            & $builder -ImageOutput $ImagePath
        }
        "D" {
            $releaseUrl = "https://api.github.com/repos/Slackwise/guix-wsl2/releases/latest"
            $release = Invoke-RestMethod -Uri "$($releaseUrl)?request=$([guid]::NewGuid().ToString('N'))" `
                -Headers @{ "User-Agent" = "guix-wsl2-installer"; "Cache-Control" = "no-cache" }
            $imageAssets = @($release.assets | Where-Object { $_.name -ceq "guix-wsl2-x86_64.tar.gz" })
            $checksumAssets = @($release.assets | Where-Object { $_.name -ceq "SHA256SUMS" })
            if ($imageAssets.Count -ne 1 -or $checksumAssets.Count -ne 1 -or
                -not $imageAssets[0].browser_download_url -or -not $checksumAssets[0].browser_download_url) {
                throw "The latest Guix WSL release does not have exactly one image and checksum."
            }

            $downloadDir = Join-Path ([IO.Path]::GetDirectoryName($ImagePath)) "guix-wsl-download-$([guid]::NewGuid().ToString('N'))"
            $downloadImage = Join-Path $downloadDir "guix-wsl2-x86_64.tar.gz"
            $downloadChecksum = Join-Path $downloadDir "SHA256SUMS"
            try {
                New-Item -ItemType Directory -Path $downloadDir -ErrorAction Stop | Out-Null
                Invoke-WebRequest -Uri $checksumAssets[0].browser_download_url -OutFile $downloadChecksum
                $checksums = @(Get-Content -LiteralPath $downloadChecksum | Where-Object {
                    $_ -cmatch '^([0-9a-fA-F]{64})[ \t]+\*?guix-wsl2-x86_64\.tar\.gz$'
                })
                if ($checksums.Count -ne 1) {
                    throw "Release checksum file must contain exactly one entry for the image."
                }
                $expected = ($checksums[0] -split '\s+')[0]
                Write-Host "Downloading Guix WSL release $($release.tag_name)..."
                Invoke-WebRequest -Uri $imageAssets[0].browser_download_url -OutFile $downloadImage
                if ((Get-FileHash -LiteralPath $downloadImage -Algorithm SHA256).Hash -ne $expected) {
                    throw "Downloaded Guix WSL image checksum mismatch."
                }
                [IO.File]::Move($downloadImage, $ImagePath)
                Write-Host "Downloaded image: $ImagePath"
            }
            finally {
                foreach ($file in @($downloadImage, $downloadChecksum)) {
                    if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
                }
                if ((Test-Path -LiteralPath $downloadDir -PathType Container) -and
                    @(Get-ChildItem -LiteralPath $downloadDir -Force).Count -eq 0) {
                    Remove-Item -LiteralPath $downloadDir
                }
            }
        }
        "C" {
            Write-Host "Guix WSL installation cancelled."
            return
        }
        default {
            throw "Choose B to build, D to download, or C to cancel."
        }
    }
}

if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    throw "Image not found after preparation: $ImagePath"
}
& $installer -ImagePath $ImagePath -DistributionName $DistributionName
