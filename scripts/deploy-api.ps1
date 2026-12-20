param([switch]$Apply, [switch]$InitializeToken)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$local = Join-Path $project '.local'
$null = New-Item -ItemType Directory -Force -Path $local
if (-not $Apply) {
    & python (Join-Path $PSScriptRoot 'deploy-api.py') --preview
    if ($LASTEXITCODE) { throw 'Check your local configuration.' }
    Write-Output 'Preview only. Review this target before using -Apply.'
    return
}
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
