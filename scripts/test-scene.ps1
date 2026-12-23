# Run real scene callbacks with synthetic Task results. Never load the device configuration.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
Push-Location (Split-Path $PSScriptRoot)
try {
    $scene = Get-Content components/PrivateChannelScene.brs -Raw
    $config = 'ReadAsciiFile("pkg:/config/device.json")'
    if (!$scene.Contains($config)) { throw 'Review the configuration fixture boundary.' }
    $scene = $scene.Replace($config, 'FixtureConfig()')
    $scene = $scene -creplace 'CreateObject\("roSGNode", "(\w+)"\)', 'FakeNode("$1")'
    if ($scene -match 'ReadAsciiFile|"roSGNode"|roUrlTransfer') { throw 'Unexpected scene dependency.' }
    $code = (Get-Content scripts/test-scene.brs -Raw) + "`n" + $scene
    $files = @{
        Home = 'Notify','NewShelf','ChooseRecentVersion','FilterShelf','BuildShelves','CurrentShelf','MovieName'
        VideoRatings = 'FavoritesShelf','LikedVideos'
        MovieProgress = 'FindPlaybackPosition','PlaybackTimeLabel'
    }
    foreach ($file in $files.Keys) {
        $source = Get-Content "components/$file.brs" -Raw
        foreach ($name in $files[$file]) {
            $routine = [regex]::Match($source, "(?ms)^(sub|function) $name\(.*?^end \1\b")
            if (!$routine.Success) { throw "Missing routine $name" }
            $code += "`n" + $routine.Value + "`n"
        }
    }

    # Run each payload separately. Only emit fixed labels, never interpreter output.
    $ids = @(1..25 | ForEach-Object { 'SG-{0:D2}' -f $_ })
    $ids += 'SG-26a','SG-26b','SG-26c','SG-27a','SG-27b','SG-28','SG-29','SG-30'
    $ids += @(31..49 | ForEach-Object { 'SG-{0:D2}' -f $_ })
    $failed = @()
    $warning = "Warning: XML component 'MovieApiTask' extends unknown component 'Task'. Ignoring extension."
    foreach ($id in $ids) {
        $code.Replace('CASE_ID', $id) | Set-Content .local/check-scene.brs -Encoding utf8NoBOM
        [string[]]$lines = @(& .local/node_modules/.bin/brs.cmd .local/check-scene.brs 2>&1)
        $exit = $LASTEXITCODE
        $results = @($lines | Where-Object { $_ -cne $warning -and $_ -cne 'Signal and Imagination home ready.' })
        # Missing config returns an empty string. Accept only this parser message for SG-05.
        if ($id -eq 'SG-05' -and $results.Count -eq 2 -and $results[0] -ceq 'BRIGHTSCRIPT: ERROR: ParseJSON: Data is empty') {
            $results = @($results[1])
        }
        if ($exit -eq 0 -and $results.Count -eq 1 -and $results[0] -ceq 'PASS') {
            Write-Output "[PASS] $id"
        } else {
            $failed += $id
            $reason = 'interpreter or output check'
            if ($exit -eq 0 -and $results.Count -eq 1 -and $results[0] -ceq 'FAIL') { $reason = 'assertion' }
            Write-Output "[FAIL] $id ($reason)"
        }
    }
    if ($failed.Count) { throw "Scene checks failed: $($failed -join ', ')" }
    Write-Output '[PASS] SG-01 through SG-49 simulated scene callbacks'
} finally {
    Pop-Location
}
