# Exercise the application routines with in-memory device substitutes.
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot)
try {
    [xml]$scene = Get-Content components/PrivateChannelScene.xml -Raw
    $player = $scene.SelectSingleNode("//Video[@id='player']")
    if ($player.notificationInterval -ne '1') { throw 'Expected one-second video position notifications' }
    $code = Get-Content scripts/test-state.brs -Raw
    $routines = @{
        PrivateChannelPin = 'StartPinEntry', 'HasValidPinRecord', 'IsPinIntegerType', 'StopPinEntry', 'OnPinChanged',
            'SetUpPin', 'CheckPin', 'StorePinRecord', 'PinEntryBlocked'
        MovieProgress = 'LoadPlaybackProgress', 'FindPlaybackPosition', 'OnPlaybackPosition', 'SavePlaybackPosition',
            'UpdatePlaybackProgress', 'OtherResumeEntries', 'MarkMovieWatched', 'PlaybackTimeLabel'
        PrivateChannelScene = 'OnPlayerState', 'OnKeyEvent'
        Home = 'Notify', 'MovieStatus', 'SetDetailPlayback'
        VideoRatings = 'HandleRatingKey', 'PaintRatings', 'PaintThumb', 'RatingFailureMessage', 'LoadVideoRatings', 'SaveRating', 'VideoRatingId', 'ToggleRating', 'RatingFor', 'LikedVideos'
    }
    foreach ($component in $routines.Keys) {
        $source = Get-Content "components/$component.brs" -Raw
        foreach ($name in $routines[$component]) {
            $routine = [regex]::Match($source, "(?ms)^(sub|function) $name\(.*?^end \1\b")
            if (!$routine.Success) { throw "Missing routine $name" }
            $code += "`n" + $routine.Value + "`n"
        }
    }
    $code += (Get-Content components/RegistryStorage.brs -Raw).Split("' Device adapters.")[0]
    $code += Get-Content scripts/registry-fixture.brs -Raw
    $code | Set-Content .local/check-state.brs -Encoding utf8NoBOM
    # PIN-34. Reject unexpected diagnostics without echoing their contents.
    $PSNativeCommandUseErrorActionPreference = $false
    [string[]]$lines = @(& .local/node_modules/.bin/brs.cmd .local/check-state.brs 2>&1)
    $warning = "Warning: XML component 'MovieApiTask' extends unknown component 'Task'. Ignoring extension."
    $allowed = '^(Signal and Imagination PIN (setup|unlock) required\.|Movie progress saved at +[0-9]+ seconds\.|Movie marked watched\.|complete)$'
    # PIN-05 passes a single truncated object to the pinned Node interpreter.
    $parseError = "BRIGHTSCRIPT: ERROR: ParseJSON: Expected property name or '}' in JSON at position 1 (line 1 column 2)"
    $replay = @($lines -cmatch '^PASS RW-[0-9]{2}$')
    $expectedReplay = 1..12 | ForEach-Object { 'PASS RW-{0:D2}' -f $_ }
    $unexpected = @($lines | Where-Object { $_ -cne $warning -and $_ -cnotmatch $allowed -and $_ -cnotmatch '^PASS RW-[0-9]{2}$' })
    $expectedError = $unexpected.Count -eq 1 -and $unexpected[0] -ceq $parseError
    if ($LASTEXITCODE -ne 0 -or -not $expectedError -or ($replay -join ',') -cne ($expectedReplay -join ',') -or
        $lines[-1] -cne 'complete') {
        $ids = $lines -cmatch '^FAIL (PIN|RW)-[0-9]{2}$'
        throw "State checks failed or produced unexpected output. $ids"
    }
    Write-Output '[PASS] PIN-01 through PIN-40 including playback and rating checks'

    Write-Output '[PASS] RW-01 through RW-12 including replay, alternate versions and Favorites'

    # Reuse the same extracted production routines and device substitutes.
    $registry = (Get-Content scripts/test-registry.brs -Raw) + "`n" + $code.Substring($code.IndexOf('sub BootPin('))
    $registry | Set-Content .local/check-registry.brs -Encoding utf8NoBOM
    [string[]]$lines = @(& .local/node_modules/.bin/brs.cmd .local/check-registry.brs 2>&1)
    $expected = 1..96 | ForEach-Object { 'PASS REG-{0:D2}' -f $_ }
    $results = @($lines -cmatch '^PASS REG-[0-9]{2}$')
    $unexpected = @($lines | Where-Object { $_ -cne $warning -and $_ -cnotmatch $allowed -and $_ -cnotmatch '^PASS REG-[0-9]{2}$' })
    if ($LASTEXITCODE -ne 0 -or $unexpected.Count -ne 1 -or $unexpected[0] -cne $parseError -or
        ($results -join ',') -cne ($expected -join ',') -or $lines[-1] -cne 'complete') {
        $ids = $lines -cmatch '^FAIL REG-[0-9]{2}$'
        throw "Registry checks failed or produced unexpected output. $ids"
    }
    Write-Output '[PASS] REG-01 through REG-96 including storage recovery and diagnostic privacy'
} finally {
    Pop-Location
}
