$ErrorActionPreference = "Stop"
$temp = [IO.Path]::GetFullPath($env:TEMP)
$workspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$wslRepo = Join-Path $PSScriptRoot "wsl"
$registry = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss"

function Get-Registrations {
    if (-not (Test-Path -LiteralPath $registry)) { return @() }
    return @(Get-ChildItem -LiteralPath $registry | ForEach-Object {
        Get-ItemProperty -LiteralPath $_.PSPath
    } | Where-Object { $_.DistributionName -and $_.BasePath })
}

function Get-RunningDistributions {
    $running = @(& wsl.exe --list --running --quiet)
    if ($LASTEXITCODE -ne 0) { throw "Could not list running WSL distributions." }
    return @($running | ForEach-Object { $_.ToString().Replace("`0", "").Trim() })
}

function Test-SamePath([string]$First, [string]$Second) {
    $paths = @($First, $Second) | ForEach-Object {
        if ($_.StartsWith('\\?\UNC\', [StringComparison]::OrdinalIgnoreCase)) {
            $path = '\\' + $_.Substring(8)
        } elseif ($_.StartsWith('\\?\')) {
            $path = $_.Substring(4)
        } else {
            $path = $_
        }
        [IO.Path]::GetFullPath($path).TrimEnd('\')
    }
    return [string]::Equals($paths[0], $paths[1], [StringComparison]::OrdinalIgnoreCase)
}

$registrations = @(Get-Registrations)
$running = @(Get-RunningDistributions)
$images = [Collections.Generic.List[string]]::new()
foreach ($directory in @($temp, $workspace, $PSScriptRoot, $wslRepo) | Select-Object -Unique) {
    $names = @("guix-wsl2-x86_64.tar.gz", "guix-slackwise-wsl2.tar.gz")
    if (Test-SamePath $directory $temp) {
        $names += @("guix-wsl2-production-stock.tar.gz", "guix-wsl2-production-personal.tar.gz")
    }
    foreach ($name in $names) {
        foreach ($path in @((Join-Path $directory $name), (Join-Path $directory "$name.build.json"))) {
            if (Test-Path -LiteralPath $path -PathType Leaf) {
                $item = Get-Item -LiteralPath $path -Force
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                    Write-Warning "Skipping link: $path"
                } else {
                    $images.Add($path)
                }
            }
        }
    }
}

$temporary = [Collections.Generic.List[object]]::new()
$cutoff = [DateTime]::UtcNow.AddHours(-24)
foreach ($directory in @(Get-ChildItem -LiteralPath $temp -Directory -Force)) {
    if ($directory.Name -notmatch '^guix-(builder|root-test|wsl-download)-[0-9a-f]{32}$') { continue }
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        Write-Warning "Skipping temporary directory link: $($directory.FullName)"
        continue
    }
    $kind = $Matches[1]
    $entries = @(Get-ChildItem -LiteralPath $directory.FullName -Force)
    $files = [Collections.Generic.List[object]]::new()
    $subdirectory = $null
    $unexpected = $false
    foreach ($entry in $entries) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { $unexpected = $true; break }
        if ($kind -eq "builder" -and $entry.PSIsContainer -and $entry.Name -ceq "distro") {
            $subdirectory = $entry
            foreach ($child in @(Get-ChildItem -LiteralPath $entry.FullName -Force)) {
                if ($child.PSIsContainer -or $child.Name -cne "ext4.vhdx" -or
                    ($child.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                    $unexpected = $true
                    break
                }
                $files.Add($child)
            }
        } elseif (-not $entry.PSIsContainer -and
                  (($kind -eq "builder" -and $entry.Name -cin @("ubuntu-base.tar.gz", "build.log", "build.finished")) -or
                   ($kind -eq "root-test" -and $entry.Name -ceq "ext4.vhdx") -or
                   ($kind -eq "wsl-download" -and $entry.Name -cin @("guix-wsl2-x86_64.tar.gz", "SHA256SUMS")))) {
            $files.Add($entry)
        } else {
            $unexpected = $true
        }
    }
    if ($unexpected) {
        Write-Warning "Skipping temporary directory with unexpected contents: $($directory.FullName)"
        continue
    }
    $finishedMarker = Join-Path $directory.FullName "build.finished"
    $finished = $kind -eq "builder" -and (Test-Path -LiteralPath $finishedMarker -PathType Leaf) -and
        (Get-Content -LiteralPath $finishedMarker -Raw) -ceq "guix-wsl-builder-finished-v1"
    if (-not $finished -and
        @(@($directory) + @($entries) + @($files) | Where-Object { $_.LastWriteTimeUtc -gt $cutoff }).Count -gt 0) {
        Write-Warning "Skipping recent temporary directory: $($directory.FullName)"
        continue
    }

    $expectedBase = if ($kind -eq "builder") { Join-Path $directory.FullName "distro" } else { $directory.FullName }
    $associated = @($registrations | Where-Object {
        (Test-SamePath $_.BasePath $directory.FullName) -or
        (Test-SamePath $_.BasePath (Join-Path $directory.FullName "distro"))
    })
    if ($associated.Count -gt 1 -or
        ($associated.Count -eq 1 -and ($kind -eq "wsl-download" -or
            $associated[0].DistributionName -cne $directory.Name -or
            -not (Test-SamePath $associated[0].BasePath $expectedBase)))) {
        Write-Warning "Skipping directory associated with another WSL distribution: $($directory.FullName)"
        continue
    }
    if ($associated.Count -eq 1 -and $running -contains $directory.Name -and -not $finished) {
        Write-Warning "Skipping running temporary WSL distribution: $($directory.Name)"
        continue
    }
    $temporary.Add(@{
        Directory = $directory.FullName
        Subdirectory = if ($subdirectory) { $subdirectory.FullName } else { $null }
        Files = @($files | ForEach-Object { $_.FullName })
        Distribution = if ($associated.Count -eq 1) { $directory.Name } else { $null }
        ExpectedBase = $expectedBase
        FinishedMarker = if ($finished) { $finishedMarker } else { $null }
    })
}

if ($images.Count -eq 0 -and $temporary.Count -eq 0) {
    Write-Host "No Guix WSL task artifacts to clean."
    return
}
Write-Host "The following Guix WSL artifacts will be removed:"
foreach ($path in $images) { Write-Host "  File: $path" }
foreach ($entry in $temporary) {
    if ($entry.Distribution) { Write-Host "  WSL distribution and its data: $($entry.Distribution)" }
    foreach ($path in $entry.Files) { Write-Host "  File: $path" }
    if ($entry.Subdirectory) { Write-Host "  Empty directory: $($entry.Subdirectory)" }
    Write-Host "  Empty directory: $($entry.Directory)"
}
if ((Read-Host "Type CLEAN to confirm").Trim() -cne "CLEAN") {
    Write-Host "Guix WSL cleanup cancelled."
    return
}

foreach ($path in $images) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
        ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Image changed before cleanup: $path"
    }
    Remove-Item -LiteralPath $path -Force
}
foreach ($entry in $temporary) {
    foreach ($path in @($entry.Directory, $entry.Subdirectory)) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Container) -and
            ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Temporary directory changed into a link: $path"
        }
    }
    $currentRegistrations = @(Get-Registrations | Where-Object {
        (Test-SamePath $_.BasePath $entry.Directory) -or
        (Test-SamePath $_.BasePath (Join-Path $entry.Directory "distro"))
    })
    $finished = $false
    if ($entry.FinishedMarker) {
        if (-not (Test-Path -LiteralPath $entry.FinishedMarker -PathType Leaf) -or
            ((Get-Item -LiteralPath $entry.FinishedMarker -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            (Get-Content -LiteralPath $entry.FinishedMarker -Raw) -cne "guix-wsl-builder-finished-v1") {
            throw "Builder completion marker changed: $($entry.FinishedMarker)"
        }
        $finished = $true
    }
    if ($entry.Distribution) {
        if ($currentRegistrations.Count -ne 1 -or
            $currentRegistrations[0].DistributionName -cne $entry.Distribution -or
            -not (Test-SamePath $currentRegistrations[0].BasePath $entry.ExpectedBase) -or
            ((@(Get-RunningDistributions) -contains $entry.Distribution) -and -not $finished)) {
            throw "Temporary WSL distribution changed or started: $($entry.Distribution)"
        }
        & wsl.exe --unregister $entry.Distribution
        if ($LASTEXITCODE -ne 0) { throw "Could not unregister temporary WSL distribution: $($entry.Distribution)" }
    } elseif ($currentRegistrations.Count -ne 0) {
        throw "A WSL distribution now uses temporary directory: $($entry.Directory)"
    }
    foreach ($path in $entry.Files) {
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Temporary file changed into a link: $path"
            }
            Remove-Item -LiteralPath $path -Force
        }
    }
    foreach ($path in @($entry.Subdirectory, $entry.Directory)) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Container)) {
            if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Temporary directory changed into a link: $path"
            }
            if (@(Get-ChildItem -LiteralPath $path -Force).Count -ne 0) {
                Write-Warning "Leaving nonempty temporary directory: $path"
            } else {
                Remove-Item -LiteralPath $path
            }
        }
    }
}
Write-Host "Guix WSL cleanup complete."
