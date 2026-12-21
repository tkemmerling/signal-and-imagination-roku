param([switch]$Live)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$mode = & python -I -B -S "$PSScriptRoot/config_validation.py" --mode
if ($LASTEXITCODE) { exit 1 }
if ($mode -cne 'tmdb') {
    Write-Output 'TMDB import is disabled for this configuration.'
    exit 1
}
$tokenFile = Join-Path $PSScriptRoot '..\.local\tmdb.dpapi'
$previousToken = $env:TMDB_READ_TOKEN
try {
    if (Test-Path -LiteralPath $tokenFile) {
        $secure = Get-Content -LiteralPath $tokenFile | ConvertTo-SecureString
        $env:TMDB_READ_TOKEN = [System.Net.NetworkCredential]::new('', $secure).Password
    }
    $options = @()
    if ($Live) { $options += '--live' }
    & 'python' (Join-Path $PSScriptRoot 'cache-tmdb.py') @options
    if ($LASTEXITCODE -ne 0) { throw 'TMDB import stopped.' }
} finally {
    $env:TMDB_READ_TOKEN = $previousToken
}
