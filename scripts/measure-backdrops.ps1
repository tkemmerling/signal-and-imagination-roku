# Sample the same centered 16:9 crop as the hero Poster. Only brightness
# statistics and image basenames go into the private package.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$local = Join-Path $PSScriptRoot '../.local/owned'
$cache = Join-Path $local 'images'
$output = Join-Path $local 'backdrop-levels.json'
if (-not (Test-Path -LiteralPath $local)) { return }
$levels = [ordered]@{}
$inputsByName = [ordered]@{}
if (Test-Path -LiteralPath $cache) {
    foreach ($file in Get-ChildItem -LiteralPath $cache -File -Filter 'w1280-*.jpg' | Sort-Object Name) {
        if (-not ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            $inputsByName[$file.Name] = $file.FullName
        }
    }
}
if (Test-Path -LiteralPath (Join-Path $local 'index.json')) {
    $json = & python -B (Join-Path $PSScriptRoot 'publish-flow.py') --brightness-inputs
    if ($LASTEXITCODE) { throw 'Invalid owned backdrop inputs.' }
    $approved = $json | ConvertFrom-Json -AsHashtable
    foreach ($name in $approved.Keys) {
        $inputsByName[$name] = Join-Path $cache $approved[$name]
    }
}

foreach ($name in $inputsByName.Keys) {
    $image = $null
    $stream = $null
    $owned = $name -cmatch '^[a-f0-9]{64}\.jpg$'
    try {
        $bytes = [IO.File]::ReadAllBytes($inputsByName[$name])
        if ($owned) {
            $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
            if ("$hash.jpg" -cne $name) { throw 'Backdrop changed during measurement.' }
        }
        $stream = [IO.MemoryStream]::new($bytes, $false)
        $image = [Drawing.Bitmap]::new($stream)
        $scale = [Math]::Min($image.Width/64.0, $image.Height/36.0)
        $sum = 0
        $textArea = [Collections.Generic.List[int]]::new()
        for ($y=0; $y -lt 36; $y++) {
            $row = [int][Math]::Floor($image.Height/2 + ($y-17.5)*$scale)
            for ($x=0; $x -lt 64; $x++) {
                $col = [int][Math]::Floor($image.Width/2 + ($x-31.5)*$scale)
                $pixel = $image.GetPixel($col,$row)
                $luma = [int](0.299*$pixel.R + 0.587*$pixel.G + 0.114*$pixel.B)
                $sum += $luma
                if ($x -ge 3 -and $x -le 41 -and $y -ge 4 -and $y -le 24) {
                    $textArea.Add($luma)
                }
            }
        }
        $textArea.Sort()
        $levels[$name] = @([int]($sum/2304), $textArea[[int]($textArea.Count*0.95)])
    } catch {
        if ($owned) { throw 'Owned backdrop measurement failed. Review the approved image.' }
        Write-Warning 'Unreadable backdrop. Using standard shading.'
    } finally {
        if ($image) { $image.Dispose() }
        if ($stream) { $stream.Dispose() }
    }
}
$temp = Join-Path $local ([IO.Path]::GetRandomFileName())
try {
    $levels | ConvertTo-Json -Compress | Set-Content -LiteralPath $temp -Encoding utf8NoBOM
    [IO.File]::Move($temp, $output, $true)
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
Write-Output "Measured $($levels.Count) backdrops for movie details."
