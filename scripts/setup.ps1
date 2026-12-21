# Preview by default. Run with -Apply to install local dependencies.
[CmdletBinding()]
param([switch]$Apply, [switch]$Help)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
if ($Help) {
    Write-Output @'
Windows, PowerShell 7, Python 3.12, Node.js 22 and npm are required.
./scripts/setup.ps1          Preview the plan without installing anything.
./scripts/setup.ps1 -Apply   Install local tools using the package registries.
./scripts/setup.ps1 -Help    Show this help.
'@
    exit 0
}
. "$PSScriptRoot/setup-common.ps1"
$root = Split-Path -Parent $PSScriptRoot
$envDir = Join-Path $root '.venv'
$venv = Join-Path $envDir 'Scripts/python.exe'
$originalPath = $env:PATH

function Get-PythonPlan {
    if (!(Test-Path -LiteralPath $envDir)) { return 'CREATE' }
    Assert-SetupDirectory $envDir -Recursive
    $cfg = Get-Content -LiteralPath "$envDir/pyvenv.cfg"
    if (!($cfg -match '^include-system-site-packages\s*=\s*false$')) { throw 'Invalid environment' }
    # Inspect local distributions without loading site customizations or importing packages.
    $inspect = @'
import sys
from importlib.metadata import distributions
from pathlib import Path

assert sys.version_info[:2] == (3, 12)
site = Path(sys.executable).parents[1] / "Lib/site-packages"
pins = dict(line.split("==") for line in Path(sys.argv[1]).read_text().splitlines() if line)
found = {}
for dist in distributions(path=[str(site)]):
    name = dist.name.lower().replace("_", "-")
    if name in pins and dist.version != pins[name]:
        sys.exit(1)
    found[name] = dist.version
if "pip" not in found:
    sys.exit(1)
print("REUSE" if pins.keys() <= found.keys() else "INSTALL")
'@
    $plan = Get-ProbeResult $venv @('-I','-B','-S','-c',$inspect,"$root/tools/requirements.txt") '^(REUSE|INSTALL)$'
    if (!$plan) { throw 'Invalid Python tools' }
    return $plan
}

function Invoke-LocalPip([string[]]$Options) {
    & $venv -I -B -m pip --isolated --require-virtualenv --disable-pip-version-check @Options *> $null
    if ($LASTEXITCODE -ne 0) { throw 'pip failed' }
}

$failure = 'Resolve prerequisite errors before installing.'
try {
    & "$PSScriptRoot/doctor.ps1" -PrerequisitesOnly
    if ($LASTEXITCODE -ne 0) { throw 'Missing prerequisites' }
    $failure = 'Check .venv for incompatible versions, missing pip or links. See docs/troubleshooting.md.'
    foreach ($file in 'requirements.txt','tools/requirements.txt') {
        if (!(Test-Path -LiteralPath "$root/$file" -PathType Leaf)) { throw 'Missing requirements' }
    }
    $plan = Get-PythonPlan
    Write-Output "[$plan] Project Python environment and dependencies"
    $failure = 'Check .local for linked paths or conflicting JavaScript tools. See docs/troubleshooting.md.'
    & "$PSScriptRoot/install-tools.ps1" -Preview
    if (!$Apply) {
        Write-Output 'Preview only. Run & ./scripts/setup.ps1 -Apply to install and verify.'
        exit 0
    }

    if ($plan -eq 'CREATE') {
        $failure = 'Environment creation failed. Inspect .venv before retrying.'
        $python = Get-SetupPython
        & $python -I -B -m venv $envDir *> $null
        if ($LASTEXITCODE -ne 0) { throw 'venv failed' }
        Write-Output '[PASS] Created .venv'
    }
    $failure = 'Python installation failed. Check registry access and inspect .venv before retrying.'
    if ($plan -ne 'REUSE') {
        Invoke-LocalPip @('install','--only-binary=:all:','-r',"$root/requirements.txt",'-c',"$root/tools/requirements.txt")
    }
    $failure = 'Python dependency verification failed. See docs/troubleshooting.md.'
    Invoke-LocalPip @('check')
    if ((Get-PythonPlan) -ne 'REUSE') { throw 'Missing dependencies' }
    Write-Output '[PASS] Python dependencies verified'
    $failure = 'JavaScript installation failed. Check registry access and see docs/troubleshooting.md.'
    & "$PSScriptRoot/install-tools.ps1"
    $failure = 'Final diagnostics failed. Review the failed checks above.'
    $env:PATH = "$envDir\Scripts;$originalPath"
    & "$PSScriptRoot/doctor.ps1"
    if ($LASTEXITCODE -ne 0) { throw 'Verification failed' }
    Write-Output 'In your shell, run & .\.venv\Scripts\Activate.ps1 then & ./scripts/check.ps1'
} catch {
    Write-Output "[FAIL] $failure"
    exit 1
} finally {
    $env:PATH = $originalPath
}
exit 0
