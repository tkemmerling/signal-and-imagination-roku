# Read-only local checks. Exit 0 when ready, 1 when a required check fails.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = Split-Path -Parent $PSScriptRoot
$script:failures = 0

function Write-SetupResult([bool]$Ready, $Label, $Fix) {
    if ($Ready) {
        Write-Output "[PASS] $Label"
    } else {
        $script:failures++
        Write-Output "[FAIL] $Label. $Fix"
    }
}

# Keep raw command output, paths and errors out of shareable diagnostics.
function Format-DetectedValue($Value) {
    if ($Value) { return $Value }
    return 'unavailable'
}

function Get-ProbeResult($Program, [string[]]$Arguments, $Pattern) {
    try {
        $result = & $Program @Arguments 2>$null
        if ($LASTEXITCODE -eq 0 -and $result -is [string] -and $result -cmatch $Pattern) {
            return $result
        }
    } catch {
        return $null
    }
}

Write-Output 'Signal and Imagination | Local setup diagnostics'
Write-SetupResult ($IsWindows -eq $true) 'Windows' 'Use Windows for the project scripts.'
Write-SetupResult ($PSVersionTable.PSVersion.Major -eq 7) "PowerShell $($PSVersionTable.PSVersion)" 'Open PowerShell 7.'

$python = (Get-Command python.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if ($python -like '*\Microsoft\WindowsApps\python.exe') {
    $python = $null  # Avoid launching the Microsoft Store stub.
}
$versionArgs = @('-I', '-B', '-S', '--version')
$pattern = '^Python \d+\.\d+\.\d+$'
$version = Get-ProbeResult $python $versionArgs $pattern
Write-SetupResult ($version -like 'Python 3.12.*') "Python on PATH ($(Format-DetectedValue $version))" 'Select Python 3.12 on PATH outside the WindowsApps alias.'
$node = Get-ProbeResult 'node.exe' @('--version') '^v\d+\.\d+\.\d+$'
Write-SetupResult ($node -like 'v22.*') "Node.js ($(Format-DetectedValue $node))" 'Install Node.js 22 or select it on PATH.'
$npm = Get-Command npm.cmd -CommandType Application -ErrorAction SilentlyContinue
Write-SetupResult ($null -ne $npm) 'npm.cmd on PATH' 'Install npm with Node.js 22.'

$venv = Join-Path $root '.venv\Scripts\python.exe'
$localVersion = Get-ProbeResult $venv $versionArgs $pattern
$ready = ($localVersion -like 'Python 3.12.*') -and (Test-Path -LiteralPath "$root/.venv/pyvenv.cfg" -PathType Leaf)
Write-SetupResult $ready 'Project Python 3.12 environment' 'Check .venv or create it with python -m venv .venv.'
if ($ready) {
    # Windows can spell the same environment with a short or long directory name.
    $probe = 'from pathlib import Path; import sys; print(Path(sys.executable).resolve() == Path(sys.argv[1]).resolve())'
    $selected = Get-ProbeResult $python @('-I', '-B', '-S', '-c', $probe, $venv) '^True$'
    Write-SetupResult ($selected -eq 'True') 'Project Python selected' 'Run & .\.venv\Scripts\Activate.ps1 from the project root.'
    foreach ($module in 'pip', 'boto3', 'requests') {
        $probe = "import sys, pathlib, importlib.machinery as m; p = pathlib.Path(sys.executable).parents[1] / 'Lib/site-packages'; print(m.PathFinder.find_spec('$module', [str(p)]) is not None)"
        $found = Get-ProbeResult $venv @('-I', '-B', '-S', '-c', $probe) '^True$'
        Write-SetupResult ($found -eq 'True') "Python module $module" 'Follow the Python installation steps in docs/installation.md.'
    }
} else {
    Write-Output '[SKIP] Python modules require the project environment.'
}

foreach ($file in '.bin/brs.cmd', '.bin/bsc.cmd', 'jpeg-js/package.json') {
    $installed = Test-Path -LiteralPath "$root/.local/node_modules/$file" -PathType Leaf
    Write-SetupResult $installed "Local tool $file" 'Run & ./scripts/install-tools.ps1 from the project root.'
}

if ($version -like 'Python 3.12.*') {
    $count = Get-ProbeResult $python @('-I', '-B', '-S', "$PSScriptRoot/package_files.py") '^\d+$'
    Write-SetupResult ($null -ne $count) "Default package files ($(Format-DetectedValue $count))" 'Check scripts/package-files.txt for invalid, missing or linked files.'
} else {
    Write-Output '[SKIP] Package validation requires Python 3.12.'
}

Write-Output 'No deployment settings, AWS services or Roku devices checked.'
if ($script:failures) {
    Write-Output "$script:failures required checks failed. See docs/installation.md."
    exit 1
}
Write-Output 'Prerequisites found. Run & ./scripts/check.ps1 from the project root for offline verification.'
exit 0
