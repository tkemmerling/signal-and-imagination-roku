# Run application routines with the same in-memory store and clock as test-state.
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot)
try {
    $code = Get-Content scripts/test-playback-recovery.brs -Raw
    $files = @{
        'scripts/test-state.brs' = 'ResetTimer', 'Elapsed'
        'components/MovieProgress.brs' = 'LoadPlaybackProgress', 'FindPlaybackPosition', 'OnPlaybackPosition', 'SavePlaybackPosition',
            'UpdatePlaybackProgress', 'OtherResumeEntries', 'MarkMovieWatched'
        'components/PrivateChannelScene.brs' = 'OnResumeButton', 'RequestPlayback', 'OnPlayerState'
    }
    foreach ($file in $files.Keys) {
        $source = Get-Content $file -Raw
        foreach ($name in $files[$file]) {
            $routine = [regex]::Match($source, "(?ms)^(sub|function) $name\(.*?^end \1\b")
            if (!$routine.Success) { throw "Missing routine $name" }
            $code += "`n" + $routine.Value + "`n"
        }
    }
    $code += (Get-Content components/RegistryStorage.brs -Raw).Split("' Device adapters.")[0]
    $code += Get-Content scripts/registry-fixture.brs -Raw
    $code | Set-Content .local/check-recovery.brs -Encoding utf8NoBOM
    [string[]]$lines = @(& .local/node_modules/.bin/brs.cmd .local/check-recovery.brs 2>&1)
    # URL-15. Reject unexpected output without replaying potentially private values.
    $warning = "Warning: XML component 'MovieApiTask' extends unknown component 'Task'. Ignoring extension."
    $diagnostics = $lines -cne $warning
    $unexpected = $diagnostics -cnotmatch '^(Movie playback error code: +403|Movie progress saved at +30 seconds\.|Movie marked watched\.|complete)$'
    if ($LASTEXITCODE -ne 0 -or $unexpected.Count -gt 0 -or $lines[-1] -cne 'complete') {
        $ids = $lines -cmatch '^FAIL URL-[0-9]{2}$'
        throw "Playback recovery failed or unexpected diagnostics detected. $ids"
    }
    Write-Output '[PASS] Playback requests, checkpoint recovery and completion'
} finally {
    Pop-Location
}
