$ErrorActionPreference = "Stop"
$script = Join-Path (Split-Path $PSScriptRoot -Parent) "import-wsl-test.ps1"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-wsl-import-test-$([guid]::NewGuid().ToString('N'))"
$image = Join-Path $temp "image.tar.gz"
$install = Join-Path $temp "distro"
$mockRepo = Join-Path $temp "mock-repo"
$mockWslDir = Join-Path $mockRepo "wsl"
$productionScript = Join-Path $mockRepo "import-wsl.ps1"
$stockBuilder = Join-Path $mockWslDir "build.ps1"
$vmBuilder = Join-Path $mockWslDir "build-vm.ps1"
$personalBuilder = Join-Path $mockRepo "setup-wsl.ps1"
$productionImage = Join-Path $temp "production.tar.gz"
$stockImage = Join-Path $temp "guix-wsl2-production-stock.tar.gz"
$personalImage = Join-Path $temp "guix-wsl2-production-personal.tar.gz"
$vmImage = Join-Path $temp "guix-wsl2-production-vm.tar.gz"
$defaultInstallRoot = Join-Path $temp "WSL"
$defaultInstall = Join-Path $defaultInstallRoot "Guix"
$previousTemp = $env:TEMP
$previousLocalAppData = $env:LOCALAPPDATA
$global:mockWslCalls = [Collections.Generic.List[string]]::new()
$global:mockBuildCalls = [Collections.Generic.List[string]]::new()
$global:mockBuildMode = "Success"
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

    New-Item -ItemType Directory -Path $mockWslDir | Out-Null
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) "import-wsl.ps1") -Destination $productionScript
    @'
param([string]$ImageOutput, [string]$ReleaseVersion)
$global:mockBuildCalls.Add("Stock|$ReleaseVersion|$ImageOutput")
if ($global:mockBuildMode -eq "Fail") { throw "Mock build failed" }
if ($global:mockBuildMode -eq "Success") { [IO.File]::WriteAllText($ImageOutput, "stock") }
'@ | Set-Content -LiteralPath $stockBuilder
    @'
param([string]$ImageOutput)
$global:mockBuildCalls.Add("VmStock|$ImageOutput")
if ($global:mockBuildMode -eq "Fail") { throw "Mock build failed" }
if ($global:mockBuildMode -eq "Success") { [IO.File]::WriteAllText($ImageOutput, "vm") }
'@ | Set-Content -LiteralPath $vmBuilder
    @'
param([string]$ImageOutput)
$global:mockBuildCalls.Add("Personal|$ImageOutput")
if ($global:mockBuildMode -eq "Fail") { throw "Mock build failed" }
if ($global:mockBuildMode -eq "Success") { [IO.File]::WriteAllText($ImageOutput, "personal") }
'@ | Set-Content -LiteralPath $personalBuilder

    $global:mockListExitCode = 0
    $global:mockStartExitCode = 0
    $env:TEMP = $temp
    $env:LOCALAPPDATA = $temp
    foreach ($configuration in @("Stock", "Personal", "VmStock")) {
        $global:mockWslCalls.Clear()
        $global:mockBuildCalls.Clear()
        $selectedImage = switch ($configuration) {
            "Stock" { $stockImage }
            "Personal" { $personalImage }
            "VmStock" { $vmImage }
        }
        & $productionScript -Configuration $configuration -DistributionName Guix
        $expectedBuild = if ($configuration -eq "Stock") { "Stock|1.5.0|$selectedImage" } else { "$configuration|$selectedImage" }
        if ($global:mockBuildCalls.Count -ne 1 -or $global:mockBuildCalls[0] -ne $expectedBuild -or
            $global:mockWslCalls.Count -ne 3 -or
            $global:mockWslCalls[1] -ne "--import|Guix|$defaultInstall|$selectedImage|--version|2" -or
            $global:mockWslCalls[2] -ne "-d|Guix") {
            throw "$configuration production build and install did not use the expected commands."
        }
        Remove-Item -LiteralPath $defaultInstall
        Remove-Item -LiteralPath $selectedImage
    }
    $env:TEMP = $previousTemp
    $env:LOCALAPPDATA = $previousLocalAppData

    $global:mockWslCalls.Clear()
    $global:mockBuildCalls.Clear()
    $global:mockDistributions = @("G`0u`0i`0x`0")
    Assert-Fails { & $productionScript -Configuration Stock -ImagePath $productionImage -DistributionName Guix -InstallPath $install } "distribution already exists"
    if ($global:mockBuildCalls.Count -ne 0 -or $global:mockWslCalls.Count -ne 1) {
        throw "Existing distribution was not rejected before building."
    }
    $global:mockWslCalls.Clear()
    $global:mockDistributions = @("G`0u`0i`0x`0V`0M`0")
    Assert-Fails { & $productionScript -Configuration VmStock -ImagePath $productionImage -DistributionName GuixVM -InstallPath $install } "distribution already exists"
    if ($global:mockBuildCalls.Count -ne 0 -or $global:mockWslCalls.Count -ne 1) {
        throw "Existing VM distribution was not rejected before building."
    }

    $global:mockDistributions = @("Ubuntu-24.04")
    $global:mockWslCalls.Clear()
    [IO.File]::WriteAllText($productionImage, "existing")
    Assert-Fails { & $productionScript -Configuration Personal -ImagePath $productionImage -DistributionName Guix -InstallPath $install } "Image output already exists"
    if ($global:mockBuildCalls.Count -ne 0 -or $global:mockWslCalls.Count -ne 0 -or
        [IO.File]::ReadAllText($productionImage) -ne "existing") {
        throw "Existing production image was not preserved."
    }
    Remove-Item -LiteralPath $productionImage

    New-Item -ItemType Directory -Path $install | Out-Null
    Assert-Fails { & $productionScript -Configuration Personal -ImagePath $productionImage -DistributionName Guix -InstallPath $install } "Install path already exists"
    if ($global:mockBuildCalls.Count -ne 0 -or $global:mockWslCalls.Count -ne 0) {
        throw "Existing production install path was not rejected before building."
    }
    Remove-Item -LiteralPath $install

    foreach ($mode in @("Fail", "NoOutput")) {
        $global:mockBuildMode = $mode
        $global:mockWslCalls.Clear()
        $expectedError = if ($mode -eq "Fail") { "Mock build failed" } else { "Image build did not produce" }
        Assert-Fails { & $productionScript -Configuration Stock -ImagePath $productionImage -DistributionName Guix -InstallPath $install } $expectedError
        if ($global:mockWslCalls.Count -ne 1 -or (Test-Path -LiteralPath $install)) {
            throw "Failed build did not stop before import."
        }
    }
    Write-Host "WSL importer checks passed."
}
finally {
    $env:TEMP = $previousTemp
    $env:LOCALAPPDATA = $previousLocalAppData
    if (Test-Path -LiteralPath $install) { Remove-Item -LiteralPath $install }
    if (Test-Path -LiteralPath $defaultInstall) { Remove-Item -LiteralPath $defaultInstall }
    if (Test-Path -LiteralPath $defaultInstallRoot) { Remove-Item -LiteralPath $defaultInstallRoot }
    if (Test-Path -LiteralPath $image) { Remove-Item -LiteralPath $image }
    if (Test-Path -LiteralPath $productionImage) { Remove-Item -LiteralPath $productionImage }
    if (Test-Path -LiteralPath $stockImage) { Remove-Item -LiteralPath $stockImage }
    if (Test-Path -LiteralPath $personalImage) { Remove-Item -LiteralPath $personalImage }
    if (Test-Path -LiteralPath $vmImage) { Remove-Item -LiteralPath $vmImage }
    if (Test-Path -LiteralPath $stockBuilder) { Remove-Item -LiteralPath $stockBuilder }
    if (Test-Path -LiteralPath $vmBuilder) { Remove-Item -LiteralPath $vmBuilder }
    if (Test-Path -LiteralPath $personalBuilder) { Remove-Item -LiteralPath $personalBuilder }
    if (Test-Path -LiteralPath $productionScript) { Remove-Item -LiteralPath $productionScript }
    if (Test-Path -LiteralPath $mockWslDir) { Remove-Item -LiteralPath $mockWslDir }
    if (Test-Path -LiteralPath $mockRepo) { Remove-Item -LiteralPath $mockRepo }
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
