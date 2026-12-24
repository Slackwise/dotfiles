$ErrorActionPreference = "Stop"
$script = Join-Path (Split-Path $PSScriptRoot -Parent) "import-wsl-test.ps1"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-wsl-import-test-$([guid]::NewGuid().ToString('N'))"
$image = Join-Path $temp "image.tar.gz"
$install = Join-Path $temp "distro"
$global:mockWslCalls = [Collections.Generic.List[string]]::new()
$global:mockDistributions = @("Ubuntu-24.04")
$global:mockListExitCode = 0
$global:mockImportExitCode = 0
$global:mockStartExitCode = 0

function wsl.exe {
    $global:mockWslCalls.Add(($args -join "|"))
    $global:LASTEXITCODE = 0
    switch ($args[0]) {
        "--list" {
            $global:LASTEXITCODE = $global:mockListExitCode
            $global:mockDistributions
        }
        "--import" { $global:LASTEXITCODE = $global:mockImportExitCode }
        "-d" { $global:LASTEXITCODE = $global:mockStartExitCode }
        default { throw "Unexpected WSL command: $args" }
    }
}

function Assert-Fails([scriptblock]$Action, [string]$Expected) {
    try {
        & $Action
    } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected failure containing: $Expected"
}

try {
    New-Item -ItemType Directory -Path $temp | Out-Null
    [IO.File]::WriteAllText($image, "test image")

    & $script -ImagePath $image -InstallPath $install
    if ($global:mockWslCalls.Count -ne 3 -or
        $global:mockWslCalls[1] -ne "--import|GuixTest|$install|$image|--version|2" -or
        $global:mockWslCalls[2] -ne "-d|GuixTest") {
        throw "Expected image import and interactive startup."
    }
    Remove-Item -LiteralPath $install

    $global:mockWslCalls.Clear()
    $global:mockDistributions = @("g`0u`0i`0x`0t`0e`0s`0t`0")
    Assert-Fails { & $script -ImagePath $image -InstallPath $install } "distribution already exists"
    if ((Test-Path -LiteralPath $install) -or $global:mockWslCalls.Count -ne 1) {
        throw "Existing distribution was not preserved."
    }

    $global:mockWslCalls.Clear()
    New-Item -ItemType Directory -Path $install | Out-Null
    Assert-Fails { & $script -ImagePath $image -InstallPath $install } "Install path already exists"
    if ($global:mockWslCalls.Count -ne 0) { throw "Existing install path was not preserved." }
    Remove-Item -LiteralPath $install

    $global:mockWslCalls.Clear()
    $global:mockDistributions = @("Ubuntu-24.04")
    $global:mockImportExitCode = 1
    Assert-Fails { & $script -ImagePath $image -InstallPath $install } "WSL import failed"
    if ($global:mockWslCalls.Count -ne 2 -or -not (Test-Path -LiteralPath $install)) {
        throw "Failed import was not stopped and retained for inspection."
    }
    Remove-Item -LiteralPath $install

    $global:mockWslCalls.Clear()
    $global:mockImportExitCode = 0
    $global:mockStartExitCode = 1
    Assert-Fails { & $script -ImagePath $image -InstallPath $install } "WSL startup failed"
    if ($global:mockWslCalls.Count -ne 3 -or -not (Test-Path -LiteralPath $install)) {
        throw "Failed startup did not retain the imported distribution."
    }
    Remove-Item -LiteralPath $install

    $global:mockWslCalls.Clear()
    $global:mockListExitCode = 1
    Assert-Fails { & $script -ImagePath $image -InstallPath $install } "Could not list WSL distributions"
    if ($global:mockWslCalls.Count -ne 1 -or (Test-Path -LiteralPath $install)) {
        throw "Failed WSL list was not rejected before import."
    }

    $global:mockWslCalls.Clear()
    Assert-Fails { & $script -ImagePath (Join-Path $temp "missing.tar.gz") -InstallPath $install } "Image not found"
    if ($global:mockWslCalls.Count -ne 0) { throw "WSL was invoked without an image." }
    Write-Host "WSL test importer checks passed."
}
finally {
    if (Test-Path -LiteralPath $install) { Remove-Item -LiteralPath $install }
    if (Test-Path -LiteralPath $image) { Remove-Item -LiteralPath $image }
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
