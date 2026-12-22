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

function Get-SetupPython {
    $python = (Get-Command python.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    if ($python -like '*\Microsoft\WindowsApps\python.exe') {
        $python = $null  # Avoid launching the Microsoft Store stub.
    }
    return $python
}

function Assert-SetupDirectory($Path, [switch]$Recursive) {
    if (!(Test-Path -LiteralPath $Path)) { return }
    $item = Get-Item -LiteralPath $Path -Force
    if (!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Unsafe installation directory'
    }
    if ($Recursive) {
        # PowerShell does not follow directory links without -FollowSymlink.
        $link = Get-ChildItem -LiteralPath $Path -Force -Recurse -Attributes ReparsePoint |
            Select-Object -First 1
        if ($link) { throw 'Linked installation content' }
    }
}


# Check the required files without running code from an unverified installation.
# Start at .local (or the fresh npm stage) and reject linked parents before descending.
function Test-LocalToolFile($Directory, $RelativePath) {
    try {
        $path = $Directory
        foreach ($part in ("node_modules/$RelativePath" -split '/')) {
            Assert-SetupDirectory $path
            $path = Join-Path $path $part
        }
        $item = Get-Item -LiteralPath $path -Force -ErrorAction Stop
        return ($item -is [IO.FileInfo] -and !$item.LinkType -and
            !($item.Attributes -band [IO.FileAttributes]::ReparsePoint))
    } catch {
        return $false
    }
}

function Get-LocalToolStatus($Directory) {
    $required = @(
        '.bin/brs.cmd', '@rokucommunity/brs/bin/cli.js'
        '.bin/bsc.cmd', 'brighterscript/dist/cli.js'
        'jpeg-js/package.json', 'jpeg-js/index.js'
    )
    foreach ($file in $required) {
        [pscustomobject]@{ File = $file; Ready = Test-LocalToolFile $Directory $file }
    }
}
