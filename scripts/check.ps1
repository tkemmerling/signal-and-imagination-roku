# Run from a checkout with the documented local tools installed.
# No live device, credentials or deployment required.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Push-Location (Split-Path $PSScriptRoot)
try {
    Write-Output 'Signal and Imagination | Offline verification'
    Write-Output 'Tests use simulated cloud services and device state.'
    python -I -B -S scripts/check-workspace.py
    python -I -B -S scripts/test-workspace.py
    Write-Output '[PASS] Portable workspace checks and offline workspace tests'
    foreach ($file in Get-ChildItem scripts/*.ps1) {
        $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
        if ($errors) { throw ($errors -join [Environment]::NewLine) }
    }
    Write-Output '[PASS] PowerShell syntax'
    foreach ($file in Get-ChildItem components/*.xml) {
        [void][xml](Get-Content -Raw $file.FullName)
    }
    Get-Content -Raw config.example.json | ConvertFrom-Json | Out-Null
    Write-Output '[PASS] XML and configuration'
    foreach ($file in Get-ChildItem scripts/*.py, api/*.py) {
        python -B -c "import pathlib, sys; p = pathlib.Path(sys.argv[1]); compile(p.read_bytes(), str(p), 'exec')" $file.FullName
    }
    Write-Output '[PASS] Python syntax'
    node --check scripts/render-flow.cjs
    Write-Output '[PASS] JavaScript syntax'
    python -I -B -S scripts/test-requirements.py
    python -I -B -S scripts/test-install-python.py
    Write-Output '[PASS] Python dependency policy and simulated installation'
    python -B scripts/test-setup.py
    Write-Output '[PASS] Setup diagnostics'
    python -B scripts/test-installer.py
    Write-Output '[PASS] Guided installer'
    python -B scripts/test-config.py
    Write-Output '[PASS] Local configuration validation and privacy'
    python -B scripts/test-diagnostics.py
    Write-Output '[PASS] Operator diagnostic privacy and recovery guidance'
    python -B scripts/test-portability.py
    Write-Output '[PASS] Package integrity, portability and simulated AWS deployment'
    python -B scripts/test-metadata.py
    Write-Output '[PASS] Metadata and simulated artwork publication'
    python -B scripts/test-verify-playback.py
    Write-Output '[PASS] Simulated playback verification'
    python -B scripts/test-playback-urls.py
    Write-Output '[PASS] Playback signing and simulated link expiration'
    & ./scripts/test-playback-recovery.ps1
    & ./scripts/test-turns.ps1
    & ./scripts/test-state.ps1
    & ./.local/node_modules/.bin/bsc.cmd --create-package false --copy-to-staging false --files "manifest" "source/**/*" "components/**/*"
    Write-Output '[PASS] BrighterScript validation'
    & ./scripts/test-scene.ps1
    Write-Output 'All offline checks passed.'
    Write-Output 'Physical Roku testing and cloud deployment were skipped.'
} finally {
    Pop-Location
}
