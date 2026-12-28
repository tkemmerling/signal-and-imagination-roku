# Release checklist

Use a clean clone of the candidate revision. Record the Git revision, manifest version, test results and any skipped checks in a private review. Keep credentials, real media names and device captures out of issue reports.

## Offline review

1. Follow [installation](installation.md#set-up-the-tools) from a fresh directory. Confirm that the [README](../README.md) and [manifest](../manifest) versions agree.
2. Run `./scripts/check.ps1` and the [package file check](installation.md#check-the-package). The default package test uses the real allowlist, a dummy endpoint and a dummy credential. It checks ZIP integrity, file contents, static package references and generated settings in memory. It excludes the optional TMDB logo.
3. Review the [package list](../scripts/package-files.txt), asset rights, notices, changes since the previous review and any dependency warnings. Verify that the [workflow](../.github/workflows/ci.yml) checks pass on the candidate before tagging.
4. Review every branch and tag intended for publication. Check author and committer emails as well as file contents, commit messages and historical paths. Scan the full history and the proposed changes for secrets. A clean automated scan can still miss personal details.
5. Confirm that the offline suite reports `[PASS] Operator diagnostic privacy and recovery guidance`. To rerun those tests alone, use `python -B scripts/test-diagnostics.py`. Check the [troubleshooting guide](troubleshooting.md#deployment-and-access) against both deployment and installer codes. Use synthetic errors only.
6. Check `git status --short` for unexpected files. Keep local reports and generated packages private.

## Developer preview review

Record the scope of testing in the change log. If no physical test device is available, identify installation, playback and registry preservation as unverified. Confirm that installation guidance recommends a fresh device slot. Publish source only and exclude configured packages, test builds and local reports.

## Fresh installation evidence

For [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13), use the [independent testing guide](independent-testing.md) and [hardware test report](hardware-test-report.md). Verify an empty developer slot before upload. Stop if any package is present, including a matching filename. A skipped upload or replacement cannot count as a fresh install.

Record the release tag, revision, manifest version, model and OS build. Report installation and checksum, startup and PIN protection, and navigation after relaunch separately. Keep upgrade evidence separate.

## Authorized device review

Use a demonstration library and an authorized development device. Follow [Roku setup](roku-setup.md). Stop if the developer slot contains another app. Preserve existing registry data and use disposable test titles for changes to history or ratings.

- Check installation, checksum and startup separately. Confirm the catalog remains hidden until unlock. Never deliberately trigger a lockout on a real device.
- Check a single title, a pair, rapid scrolling, search and a title with two versions. Inspect bright artwork, the full synopsis and focus after Back.
- Confirm moving picture and sound. Pause after five seconds, return to browsing and reopen the same version. Verify that the other version has independent progress.
- Toggle a rating and reopen the channel. Check the saved rating, Favorites and resume position. Finish one test video and confirm that only its resume entry disappears and it is marked watched.
- Replay the completed version for at least five seconds, pause and return. Check for both Watched and Resume in details and no Watched badge on the in-progress card. Finish the replay. Confirm that Play replaces Resume, Watched remains and the alternate version retains its position and rating.
- Record the control method for each playback test. Distinguish Roku External Control Protocol (ECP) commands from physical handheld input.
- Seek forward and backward on the same version. Record the position before each seek and the first stable position afterward.
- Verify pause, Back and resume. Record the saved offer and the first resumed player sample. Restore and verify the original displayed position.
- Confirm that alternate-version progress, ratings and Favorites remain unchanged.
- Record moving picture, audible sound and synchronization separately at the start and after each seek. Identify the evidence from a viewer, external measurements or player telemetry.
- Report untested handheld behavior and missing audiovisual observations explicitly. Player progression alone cannot establish what appeared on the TV or came through its speakers.

Update the [hardware test results](hardware-validation.md) with the date, model, OS build, source revision or app build, installation path, media source and control method. Separate observed results from blocked and untested checks. Link outstanding issues and omit device identifiers, private captures and credentials.

The offline harness substitutes an in-memory registry, clock and PIN digest. It cannot establish physical device persistence, digest support, rendering or playback. Record unresolved checks before deciding whether to publish.
