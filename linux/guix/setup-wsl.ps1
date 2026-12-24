param(
    [string]$ImageOutput = (Join-Path (Get-Location) "guix-slackwise-wsl2.tar.gz")
)

& (Join-Path $PSScriptRoot "wsl\build.ps1") `
    -ImageOutput $ImageOutput `
    -ChannelsFile (Join-Path $PSScriptRoot "channels.scm") `
    -SystemFile (Join-Path $PSScriptRoot "wsl-system.scm")
