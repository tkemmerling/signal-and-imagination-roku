# Troubleshooting

[Project overview](../README.md) / Troubleshooting

Start at the first failed step. Keep raw diagnostics private. See [safe reporting](../SECURITY.md) before sharing a problem.

## Local setup

| Symptom | Next check |
| --- | --- |
| Missing Python module | Activate the checkout's virtual environment and install [requirements](../requirements.txt) using the same `python` command as the wrapper. |
| Missing `brs`, `bsc` or `jpeg-js` | Run the tool installer in [installation](installation.md#set-up-the-tools) from the repository root. It installs under `.local`. |
| Missing or linked package files | Run the [package check](installation.md#check-the-package). Only TMDB mode needs the [local attribution logo](installation.md#supply-the-attribution-logo). |
| Invalid settings | Check the four exact string fields in [configuration](configuration.md). Keep the example file blank. |

### Guided setup recovery

Start with `& ./scripts/setup.ps1` on the development branch. Keep the checkout private and avoid running two installers at once. Each stage reports completion separately. A later failure leaves completed stages in place.

- **Missing tools.** Check [system requirements](installation.md#system-requirements) and reopen PowerShell 7 after changing PATH.
- **Incompatible Python environment.** Verify that `.venv` uses Python 3.12 with its own pip and no system packages. The installer stops on conflicting pins or linked directories. Use a fresh checkout if the environment is damaged or belongs to another project.
- **Download interrupted.** Check connectivity and registry access. Preview again. If the environment is compatible, rerun with `-Apply` to install missing packages. If verification fails, use a fresh checkout. Setup does not roll back Python package changes.
- **JavaScript conflict.** Check for unrelated npm manifests, a local npm configuration, links or incomplete tools. The installer stages new packages in a unique `.local/npm-stage-*` folder. An interrupted stage can remain there. Later runs use a new folder. Preserve unrelated files and use a fresh checkout if ownership is uncertain.

Never delete the entire `.local` directory to repair a tool installation. It can contain protected credentials and deployment records.

### Reading offline check results

Run [the offline checks](installation.md#run-offline-tests) from the project root. On `main`, each `[PASS]` line confirms a completed step. Look for `All offline checks passed.` and a successful exit. The v0.15.0 archives predate this summary. In those archives, check for three Python suites ending in `OK`, both BrightScript harnesses passing and a successful exit. If the checks stop early, start with the first error. Keep raw output private.

- **Deployment or publication messages.** The tests simulate AWS deployment and TMDB publication. The original v0.15.0 archives print these messages even on success. Newer checks can show them in failure diagnostics. In the offline tests, “private keys” means synthetic media object names. Real preview plans can reveal library filenames. Keep them out of version control.
- **npm deprecation warnings.** The v0.15.0 lockfile includes indirect dependencies on `urix`, `source-map-url`, `source-map-resolve`, `resolve-url` and `lodash.isequal`. If installation succeeds, continue with the offline checks. If npm exits with an error, resolve that error first. Keep the pinned versions when reproducing the preview.
- **Unknown component `Task`.** The offline BrightScript interpreter can warn that it is ignoring the `Task` extension of `MovieApiTask` during carousel and state tests. Check both harness results and the separate BrighterScript validation. These tests do not verify SceneGraph task behavior on a physical Roku.

## Deployment and access

| Symptom | Next check |
| --- | --- |
| AWS verification failed | Check the active profile, session expiry, owner account, bucket list permission and region. A successful local preview validates only the settings format. |
| Stack exists but an update stops | Compare the selected account, region, stack, bucket, project tag and saved endpoint privately. An unrelated stack needs a distinct deployment target. |
| First deployment timed out | Inspect CloudFormation events and stack status before retrying. Save the original local credential. If the stack exists without a matching deployment record, stop and reconcile the endpoint and target with the operator. |
| Missing token or unreadable protected file | Check the Windows identity and original checkout. Restore the matching protected state. Avoid generating a new credential over an established deployment. |
| Authenticated requests return 401 | Check that the device uses the current deployment and credential. Anonymous rejection during the API check is expected. |
| No videos on the first page | Confirm at least one supported nonempty video outside `_tmdb/` and check the configured bucket. |
| Playback returns 404 or range check fails | Check object availability and read permissions, then refresh the catalog. Keep signed links private. |

## Installation and device

- **Developer slot occupied.** Inspect the device's installed app. The installer intentionally stops on another package. Use a device with an available slot.
- **Upload timeout.** Check the installed app, checksum and console before retrying. A missed startup message can occur after a successful upload.
- **Unexpected PIN setup after an update.** Stop without choosing a new PIN. Leave the app and developer keys unchanged. Review [registry risks](roku-setup.md#before-installing).
- **PIN rejected or locked.** Stop entering digits. Follow the TV prompt and wait for any lockout to expire. Preserve registry data.
- **Network control refused.** Stop automated keys and check [Roku network control](roku-setup.md#optional-playback-checks). A successful query does not establish permission to send keys.
- **Progress advances but playback looks wrong.** Try a known supported file and verify video and audio directly on the TV. A position check cannot establish decoding quality.
- **No resume prompt.** Check the exact version, play past five seconds and pause before leaving. A finished file loses its resume entry.
- **No poster or wrong title.** Filename mode uses title-only cards. Otherwise check the deployed mode, installed build and [TMDB freshness](tmdb-setup.md#preview-matches) or [owned manifest](../scripts/carousel.md). Reopen after publication. Search uses the filename.
- **Audio test interrupted.** Check mute and volume on the TV before another command. Do not repeat a toggle blindly.
