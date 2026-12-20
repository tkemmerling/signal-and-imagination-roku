# Requires scripts/install-tools.ps1
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $homeCode = Get-Content components/Home.brs -Raw
    $sceneCode = Get-Content components/PrivateChannelScene.brs -Raw
    $progressCode = Get-Content components/MovieProgress.brs -Raw
    $detailStart = $homeCode.IndexOf('function DetailShadeOpacity')
    $start = $homeCode.IndexOf('function MovieStatus')
    $positionStart = $progressCode.IndexOf('function FindPlaybackPosition')
    $test = (Get-Content scripts/test-turns.brs -Raw) + "`n" +
        (Get-Content components/VideoRatings.brs -Raw) + "`n" +
        $homeCode.Substring($detailStart, $homeCode.IndexOf("' Fixed clipping") - $detailStart) + "`n" +
        $progressCode.Substring($positionStart, $progressCode.IndexOf('end function', $positionStart) - $positionStart + 'end function'.Length) + "`n" +
        $progressCode.Substring($progressCode.IndexOf('function PlaybackTimeLabel')) + "`n" +
        $homeCode.Substring($start, $homeCode.IndexOf('sub PaintCarousel') - $start) + "`n" +
        $sceneCode.Substring($sceneCode.IndexOf('sub OnStarTimeout'))
    $test | Set-Content .local/check.brs -Encoding utf8NoBOM
    $result = & .local\node_modules\.bin\brs.cmd .local/check.brs
    $result = $result | Where-Object { $_ -notmatch '^Star shortcut ' }
    if ($LASTEXITCODE -ne 0 -or ($result -join '') -ne 'complete') { throw "Scroll checks failed: $result" }
    Write-Output 'Carousel scroll checks passed.'
} finally {
    Pop-Location
}
