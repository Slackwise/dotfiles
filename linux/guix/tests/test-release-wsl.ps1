$ErrorActionPreference = "Stop"
$temp = Join-Path ([IO.Path]::GetTempPath()) "guix-token-test-$([guid]::NewGuid().ToString('N'))"
$mockRepo = Join-Path $temp "wsl"
$script = Join-Path $temp "release-wsl.ps1"
$publisher = Join-Path $mockRepo "publish-release.ps1"
$image = Join-Path $temp "image.tar.gz"
$previousToken = $env:GH_TOKEN
$previousAccount = $env:OP_ACCOUNT
$global:testTokenFields = @(
    @{ type = "CONCEALED"; label = "credential"; value = "example-token" },
    @{ type = "CONCEALED"; label = "token"; value = "example-token" }
)
$global:publisherToken = ""

function gh { }
function op {
    $global:LASTEXITCODE = 0
    switch ($args[0]) {
        "account" { '[{"account_uuid":"personal"}]' }
        "item" { @{ fields = $global:testTokenFields } | ConvertTo-Json -Depth 4 -Compress }
        default { throw "Unexpected 1Password command: $args" }
    }
}
function Assert-Fails([scriptblock]$Action, [string]$Expected) {
    try { & $Action } catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected failure containing: $Expected"
}
try {
    New-Item -ItemType Directory -Path $mockRepo | Out-Null
    Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) "release-wsl.ps1") -Destination $script
    @'
param([string]$ImagePath)
$global:publisherToken = $env:GH_TOKEN
if ($ImagePath -ne $global:testReleaseImage) { throw "Unexpected image path." }
'@ | Set-Content -LiteralPath $publisher
    [IO.File]::WriteAllText($image, "test image")
    $global:testReleaseImage = $image
    $env:OP_ACCOUNT = ""
    $env:GH_TOKEN = "previous-token"
    & $script -ImagePath $image
    if ($global:publisherToken -ne "example-token" -or $env:GH_TOKEN -ne "previous-token") {
        throw "The publisher did not receive the selected token or restore the environment."
    }
    $global:publisherToken = ""
    $global:testTokenFields[1].value = "different-token"
    Assert-Fails { & $script -ImagePath $image } "one unique"
    if ($global:publisherToken) { throw "Ambiguous credentials reached the publisher." }
    Write-Host "Release token selection tests passed."
}
finally {
    if ($null -eq $previousToken) { Remove-Item Env:\GH_TOKEN -ErrorAction SilentlyContinue }
    else { $env:GH_TOKEN = $previousToken }
    if ($null -eq $previousAccount) { Remove-Item Env:\OP_ACCOUNT -ErrorAction SilentlyContinue }
    else { $env:OP_ACCOUNT = $previousAccount }
    if (Test-Path -LiteralPath $publisher) { Remove-Item -LiteralPath $publisher }
    if (Test-Path -LiteralPath $image) { Remove-Item -LiteralPath $image }
    if (Test-Path -LiteralPath $script) { Remove-Item -LiteralPath $script }
    if (Test-Path -LiteralPath $mockRepo) { Remove-Item -LiteralPath $mockRepo }
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
