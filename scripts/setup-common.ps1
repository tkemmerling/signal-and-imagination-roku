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
