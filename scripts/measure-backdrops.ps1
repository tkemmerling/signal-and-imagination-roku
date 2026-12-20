# Sample the same centered 16:9 crop as the hero Poster. Only brightness
# statistics and image basenames go into the private package.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$local = Join-Path $PSScriptRoot '../.local/owned'
$cache = Join-Path $local 'images'
$output = Join-Path $local 'backdrop-levels.json'
if (-not (Test-Path -LiteralPath $local)) { return }
$levels = [ordered]@{}
$previous = @{}
if (Test-Path -LiteralPath $output) {
    $saved = (Get-Item -LiteralPath $output).LastWriteTimeUtc
    if ($saved -gt (Get-Item -LiteralPath $PSCommandPath).LastWriteTimeUtc) {
        $previous = Get-Content -LiteralPath $output -Raw | ConvertFrom-Json -AsHashtable
    }
}
if (Test-Path -LiteralPath $cache) {
    foreach ($file in Get-ChildItem -LiteralPath $cache -File -Filter 'w1280-*.jpg' | Sort-Object Name) {
        if ($previous.Contains($file.Name) -and $file.LastWriteTimeUtc -lt $saved) {
            $levels[$file.Name] = $previous[$file.Name]
            continue
        }
        $image = $null
        try {
            $image = [Drawing.Bitmap]::new($file.FullName)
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
            $levels[$file.Name] = @([int]($sum/2304), $textArea[[int]($textArea.Count*0.95)])
        } catch {
            Write-Warning 'Unreadable backdrop. Using standard shading.'
        } finally {
            if ($image) { $image.Dispose() }
        }
    }
}
$levels | ConvertTo-Json -Compress | Set-Content -LiteralPath $output -Encoding utf8NoBOM
Write-Output "Measured $($levels.Count) backdrops for movie details."
