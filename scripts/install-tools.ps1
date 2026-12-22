# The manual entry point and setup.ps1 use the same conservative npm plan.
[CmdletBinding()]
param([switch]$Preview)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
. "$PSScriptRoot/setup-common.ps1"
$root = Split-Path -Parent $PSScriptRoot
$localDir = Join-Path $root '.local'
$manifests = 'package.json', 'package-lock.json'

function Test-ToolFiles($Directory) {
    $modules = Join-Path $Directory 'node_modules'
    foreach ($tool in Get-LocalToolStatus $Directory) {
        if (!$tool.Ready) { return $false }
    }
    Assert-SetupDirectory $modules -Recursive
    $lock = Get-Content -Raw -LiteralPath "$root/tools/package-lock.json" | ConvertFrom-Json -AsHashtable
    foreach ($entry in $lock.packages.GetEnumerator()) {
        if (!$entry.Key -or ($entry.Value.os -and 'win32' -notin $entry.Value.os)) { continue }
        $file = Join-Path $Directory "$($entry.Key)/package.json"
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { return $false }
        $installed = Get-Content -Raw -LiteralPath $file | ConvertFrom-Json
        if ($installed.version -cne $entry.Value.version) { return $false }
    }
    return $true
}

$failure = 'Check .local for linked paths, conflicting npm files or incomplete tools. See docs/troubleshooting.md.'
try {
    Assert-SetupDirectory $localDir
    foreach ($file in $manifests) {
        $source = Get-FileHash -LiteralPath "$root/tools/$file"
        $dest = Join-Path $localDir $file
        if (Test-Path -LiteralPath $dest) {
            if ((Get-Item -Force -LiteralPath $dest).LinkType -or
                (Get-FileHash -LiteralPath $dest).Hash -ne $source.Hash) { throw 'Conflict' }
        }
    }
    foreach ($file in '.npmrc', 'npm-shrinkwrap.json') {
        if (Test-Path -LiteralPath "$localDir/$file") { throw 'Foreign project' }
    }
    if (Test-Path -LiteralPath "$localDir/node_modules") {
        foreach ($file in $manifests) {
            if (!(Test-Path -LiteralPath "$localDir/$file" -PathType Leaf)) { throw 'Missing manifest' }
        }
        if (!(Test-ToolFiles $localDir)) {
            Write-Output '[FAIL] Incomplete or incompatible JavaScript tools. Run ./scripts/doctor.ps1 to check required files.'
            throw 'Incompatible tools'
        }
        Write-Output '[REUSE] Locked JavaScript tools'
        return
    }
    Write-Output '[INSTALL] Locked JavaScript tools under .local'
    if ($Preview) { return }

    # npm ci clears its target. Only give it a fresh directory, never existing tools.
    $failure = 'npm installation failed. Check registry access and retry. See docs/troubleshooting.md.'
    $stage = Join-Path $localDir ("npm-stage-" + [guid]::NewGuid())
    [void][IO.Directory]::CreateDirectory($stage)
    foreach ($file in $manifests) { [IO.File]::Copy("$root/tools/$file", "$stage/$file") }
    & npm.cmd ci --prefix $stage --ignore-scripts --no-audit --no-fund *> $null
    if ($LASTEXITCODE -ne 0 -or !(Test-ToolFiles $stage)) { throw 'Invalid installation' }

    foreach ($file in $manifests) {
        if (!(Test-Path -LiteralPath "$localDir/$file")) {
            [IO.File]::Copy("$root/tools/$file", "$localDir/$file")
        }
    }
    [IO.Directory]::Move("$stage/node_modules", "$localDir/node_modules")
    foreach ($file in $manifests) { [IO.File]::Delete("$stage/$file") }
    [IO.Directory]::Delete($stage)
    Write-Output '[PASS] JavaScript tools installed'
} catch {
    throw $failure
}
