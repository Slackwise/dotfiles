$ErrorActionPreference = "Stop"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-clean-test-$([guid]::NewGuid().ToString('N'))"
$repo = Join-Path $temp "repo"
$guix = Join-Path $repo "linux\guix"
$script = Join-Path $guix "clean-wsl.ps1"
$oldTemp = $env:TEMP
$global:cleanAnswer = ""
$global:registrations = @()
$global:running = @()
$global:unregistered = [Collections.Generic.List[string]]::new()
$registry = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss"

function Read-Host { return $global:cleanAnswer }
function Test-Path {
    param($LiteralPath, $PathType)
    if ($LiteralPath -eq $registry) { return $true }
    return Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
}
function Get-ChildItem {
    param($LiteralPath, [switch]$Directory, [switch]$Force)
    if ($LiteralPath -eq $registry) {
        return @($global:registrations | ForEach-Object { [pscustomobject]@{ PSPath = $_.DistributionName } })
    }
    return Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters
}
function Get-ItemProperty {
    param($LiteralPath)
    return @($global:registrations | Where-Object DistributionName -eq $LiteralPath)
}
function wsl.exe {
    $global:LASTEXITCODE = 0
    switch ($args[0]) {
        "--list" { return $global:running }
        "--unregister" {
            $global:unregistered.Add($args[1])
            $global:registrations = @($global:registrations | Where-Object DistributionName -ne $args[1])
        }
        default { throw "Unexpected WSL command: $args" }
    }
}
function Set-Old([string]$Path) {
    (Get-Item -LiteralPath $Path -Force).LastWriteTimeUtc = [DateTime]::UtcNow.AddDays(-2)
}

$builderName = "guix-builder-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
$testName = "guix-root-test-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
$runningName = "guix-builder-cccccccccccccccccccccccccccccccc"
$recentName = "guix-wsl-download-dddddddddddddddddddddddddddddddd"
$unknownName = "guix-wsl-download-eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee"
$otherName = "guix-builder-ffffffffffffffffffffffffffffffff"
$finishedName = "guix-builder-11111111111111111111111111111111"
$builderDir = Join-Path $temp $builderName
$testDir = Join-Path $temp $testName
$runningDir = Join-Path $temp $runningName
$recentDir = Join-Path $temp $recentName
$unknownDir = Join-Path $temp $unknownName
$otherDir = Join-Path $temp $otherName
$finishedDir = Join-Path $temp $finishedName
$image = Join-Path $temp "guix-wsl2-x86_64.tar.gz"
$manifest = "$image.build.json"
$stock = Join-Path $temp "guix-wsl2-production-stock.tar.gz"
$builderArchive = Join-Path $builderDir "ubuntu-base.tar.gz"
$builderDistro = Join-Path $builderDir "distro"
$builderDisk = Join-Path $builderDistro "ext4.vhdx"
$testDisk = Join-Path $testDir "ext4.vhdx"
$runningDisk = Join-Path $runningDir "distro\ext4.vhdx"
$recentChecksum = Join-Path $recentDir "SHA256SUMS"
$unknownFile = Join-Path $unknownDir "user-data"
$otherDisk = Join-Path $otherDir "distro\ext4.vhdx"
$finishedDisk = Join-Path $finishedDir "distro\ext4.vhdx"
$finishedLog = Join-Path $finishedDir "build.log"
$finishedMarker = Join-Path $finishedDir "build.finished"

try {
    foreach ($dir in @($guix, $builderDistro, $testDir, (Split-Path $runningDisk), $recentDir,
                       $unknownDir, (Split-Path $otherDisk), (Split-Path $finishedDisk))) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) "clean-wsl.ps1") -Destination $script
    foreach ($file in @($image, $manifest, $stock, $builderArchive, $builderDisk, $testDisk,
                        $runningDisk, $recentChecksum, $unknownFile, $otherDisk, $finishedDisk, $finishedLog)) {
        [IO.File]::WriteAllText($file, "test")
    }
    [IO.File]::WriteAllText($finishedMarker, "guix-wsl-builder-finished-v1")
    foreach ($path in @($builderArchive, $builderDisk, $builderDistro, $builderDir, $testDisk, $testDir,
                        $runningDisk, (Split-Path $runningDisk), $runningDir, $otherDisk,
                        (Split-Path $otherDisk), $otherDir)) { Set-Old $path }
    $global:registrations = @(
        [pscustomobject]@{ DistributionName = $builderName; BasePath = "\\?\$builderDistro" },
        [pscustomobject]@{ DistributionName = $testName; BasePath = $testDir },
        [pscustomobject]@{ DistributionName = $runningName; BasePath = (Split-Path $runningDisk) },
        [pscustomobject]@{ DistributionName = "Guix"; BasePath = (Split-Path $otherDisk) },
        [pscustomobject]@{ DistributionName = $finishedName; BasePath = (Split-Path $finishedDisk) }
    )
    $global:running = @($runningName, $finishedName)
    $env:TEMP = $temp

    $global:cleanAnswer = "no"
    & $script
    if (-not (Test-Path -LiteralPath $image) -or $global:unregistered.Count -ne 0) {
        throw "Cancelled cleanup removed data."
    }

    $global:cleanAnswer = "CLEAN"
    & $script
    foreach ($path in @($image, $manifest, $stock, $builderDir, $testDir, $finishedDir)) {
        if (Test-Path -LiteralPath $path) { throw "Expected cleanup target remains: $path" }
    }
    foreach ($path in @($runningDisk, $recentChecksum, $unknownFile, $otherDisk)) {
        if (-not (Test-Path -LiteralPath $path)) { throw "Cleanup removed protected data: $path" }
    }
    if ($global:unregistered.Count -ne 3 -or $global:unregistered -notcontains $builderName -or
        $global:unregistered -notcontains $testName -or $global:unregistered -notcontains $finishedName) {
        throw "Unexpected WSL distributions were unregistered."
    }
    Write-Host "Guix cleanup task tests passed."
}
finally {
    $env:TEMP = $oldTemp
    foreach ($file in @($image, $manifest, $stock, $builderArchive, $builderDisk, $testDisk,
                        $runningDisk, $recentChecksum, $unknownFile, $otherDisk, $finishedDisk,
                        $finishedLog, $finishedMarker, $script)) {
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file -Force }
    }
    foreach ($dir in @($builderDistro, $builderDir, $testDir, (Split-Path $runningDisk), $runningDir,
                       $recentDir, $unknownDir, (Split-Path $otherDisk), $otherDir,
                       (Split-Path $finishedDisk), $finishedDir, $guix,
                       (Join-Path $repo "linux"), $repo, $temp)) {
        if ((Test-Path -LiteralPath $dir -PathType Container) -and
            @(Get-ChildItem -LiteralPath $dir -Force).Count -eq 0) { Remove-Item -LiteralPath $dir }
    }
}
