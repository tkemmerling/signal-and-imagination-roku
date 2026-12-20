# Exercise the application routines with in-memory device substitutes.
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot)
try {
    $code = Get-Content scripts/test-state.brs -Raw
    $routines = @{
        PrivateChannelPin = 'CheckPin', 'StorePinRecord', 'PinEntryBlocked'
        MovieProgress = 'FindPlaybackPosition', 'OnPlaybackPosition', 'SavePlaybackPosition',
            'UpdatePlaybackProgress', 'OtherResumeEntries', 'MarkMovieWatched'
        PrivateChannelScene = 'OnPlayerState'
        VideoRatings = 'SaveRating', 'VideoRatingId', 'ToggleRating', 'RatingFor'
    }
    foreach ($component in $routines.Keys) {
        $source = Get-Content "components/$component.brs" -Raw
        foreach ($name in $routines[$component]) {
            $routine = [regex]::Match($source, "(?ms)^(sub|function) $name\(.*?^end \1\b")
            if (!$routine.Success) { throw "Missing routine $name" }
            $code += "`n" + $routine.Value + "`n"
        }
    }
    $code | Set-Content .local/check-state.brs -Encoding utf8NoBOM
    $result = & .local/node_modules/.bin/brs.cmd .local/check-state.brs
    $checks = $result | Where-Object { $_ -notmatch '^Movie (progress saved at |marked watched\.)' }
    if ($LASTEXITCODE -ne 0 -or ($checks -join '') -ne 'complete') { throw "State checks failed: $checks" }
    Write-Output 'PIN, playback and rating checks passed.'
} finally {
    Pop-Location
}
