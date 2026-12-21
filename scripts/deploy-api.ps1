param([switch]$Apply, [switch]$InitializeToken, [switch]$ShowTarget)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$project = Split-Path -Parent $PSScriptRoot
$local = Join-Path $project '.local'
if ($ShowTarget -and $Apply) {
    Write-Output 'Use -ShowTarget only for a private preview without -Apply.'
    exit 1
}
if (-not $Apply) {
    $options = @()
    if ($ShowTarget) { $options += '--show-target' }
    & python -I -B -S "$PSScriptRoot/config_validation.py" @options
    exit $LASTEXITCODE
}
$null = & python -I -B -S "$PSScriptRoot/config_validation.py" --mode
if ($LASTEXITCODE) { exit 1 }
$tokenFile = Join-Path $local 'device-token.dpapi'
if (-not (Test-Path -LiteralPath $tokenFile)) {
    if (-not $InitializeToken -or (Test-Path (Join-Path $local 'deployment.json'))) {
        throw 'Device token missing. Restore it for an existing deployment. Use -InitializeToken only for a new installation.'
    }
    $bytes = New-Object byte[] 32
    $random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $random.GetBytes($bytes) } finally { $random.Dispose() }
    $token = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
    ConvertTo-SecureString $token -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $tokenFile
}

$encrypted = Get-Content -LiteralPath $tokenFile | ConvertTo-SecureString
$env:ROKU_MOVIES_TOKEN = [System.Net.NetworkCredential]::new('', $encrypted).Password
try {
    $python = 'python'
    & $python (Join-Path $PSScriptRoot 'deploy-api.py') --apply
    if ($LASTEXITCODE -ne 0) { throw 'Movie API deployment failed.' }
} finally {
    Remove-Item Env:ROKU_MOVIES_TOKEN -ErrorAction SilentlyContinue
}
