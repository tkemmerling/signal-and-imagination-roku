# Run from a checkout with the documented local tools installed.
# No live device, credentials or deployment required.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Push-Location (Split-Path $PSScriptRoot)
try {
    foreach ($file in Get-ChildItem scripts/*.ps1) {
        $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
        if ($errors) { throw ($errors -join [Environment]::NewLine) }
    }
    foreach ($file in Get-ChildItem components/*.xml) {
        [void][xml](Get-Content -Raw $file.FullName)
    }
    Get-Content -Raw config.example.json | ConvertFrom-Json | Out-Null
    foreach ($file in Get-ChildItem scripts/*.py, api/*.py) {
        python -B -c "import pathlib, sys; p = pathlib.Path(sys.argv[1]); compile(p.read_bytes(), str(p), 'exec')" $file.FullName
    }
    node --check scripts/render-flow.cjs
    python -B scripts/test-portability.py
    python -B scripts/test-metadata.py
    python -B scripts/test-verify-playback.py
    & ./scripts/test-turns.ps1
    & ./scripts/test-state.ps1
    & ./.local/node_modules/.bin/bsc.cmd --create-package false --copy-to-staging false --files "manifest" "source/**/*" "components/**/*"
} finally {
    Pop-Location
}
