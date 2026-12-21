param([Parameter(Mandatory)][string]$Target)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$PSNativeCommandUseErrorActionPreference = $false
$mode = & python -I -B -S "$PSScriptRoot/config_validation.py" --mode
if ($LASTEXITCODE) { exit 1 }
if ($Target -ne '--check-api' -and $mode -ceq 'owned') {
    & (Join-Path $PSScriptRoot 'measure-backdrops.ps1')
}
$tokenFile = Join-Path $project '.local/device-token.dpapi'
if (-not (Test-Path $tokenFile)) { throw 'Missing device token. Check the deployment instructions.' }
$encrypted = Get-Content -LiteralPath $tokenFile | ConvertTo-SecureString
$env:ROKU_MOVIES_TOKEN = [System.Net.NetworkCredential]::new('', $encrypted).Password
try {
    $python = 'python'
    & $python (Join-Path $PSScriptRoot 'sideload.py') $Target
    if ($LASTEXITCODE -ne 0) { throw 'Movie channel check failed.' }
} finally {
    Remove-Item Env:ROKU_MOVIES_TOKEN -ErrorAction SilentlyContinue
}
