param(
    [Parameter(Mandatory = $true)]
    [string]$ImagePath
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $ImagePath -PathType Leaf)) {
    throw "Image not found: $ImagePath. Build it first."
}
foreach ($command in @("op", "gh")) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "$command is required to publish the release."
    }
}
$itemName = "Guix WSL2 Release API Token"
if ($env:OP_ACCOUNT) {
    $accountIds = @($env:OP_ACCOUNT)
} else {
    $accountsJson = & op account list --format=json
    if ($LASTEXITCODE -ne 0) { throw "Could not list 1Password accounts." }
    $accountIds = @($accountsJson | ConvertFrom-Json | ForEach-Object { $_.account_uuid })
}
$items = @()
foreach ($accountId in $accountIds) {
    $result = @(& op item get $itemName --account $accountId --format=json 2>&1)
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Could not read the release token item from a 1Password account. Unlock or authorize 1Password, or set OP_ACCOUNT."
        continue
    }
    $items += ($result | Out-String | ConvertFrom-Json)
}
if ($items.Count -ne 1) {
    throw "Expected exactly one accessible 1Password item named '$itemName'. Unlock or authorize 1Password, or set OP_ACCOUNT."
}
$tokens = @($items[0].fields |
    Where-Object { $_.type -eq "CONCEALED" -and $_.label -in @("credential", "token") -and $_.value } |
    ForEach-Object { $_.value } | Select-Object -Unique)
if ($tokens.Count -ne 1) {
    throw "The 1Password item must contain one unique concealed credential or token value."
}
$previousToken = $env:GH_TOKEN
try {
    $env:GH_TOKEN = $tokens[0]
    & (Join-Path $PSScriptRoot "wsl\publish-release.ps1") -ImagePath $ImagePath
}
finally {
    if ($null -eq $previousToken) { Remove-Item Env:\GH_TOKEN -ErrorAction SilentlyContinue }
    else { $env:GH_TOKEN = $previousToken }
}
