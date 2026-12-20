$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Push-Location (Split-Path $PSScriptRoot)
try {
    New-Item -ItemType Directory -Force .local | Out-Null
    Copy-Item tools/package.json, tools/package-lock.json -Destination .local
    npm.cmd ci --prefix .local --ignore-scripts --no-audit --no-fund
} finally {
    Pop-Location
}
