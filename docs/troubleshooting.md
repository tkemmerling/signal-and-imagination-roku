# Troubleshooting

[Project overview](../README.md) / Troubleshooting

Start at the first failed step. Keep raw diagnostics private. See [safe reporting](../SECURITY.md) before sharing a problem.

## Local setup

| Symptom | Next check |
| --- | --- |
| Setup or diagnostic script missing | [Check the folder and version](#check-the-folder-and-version). |
| Wrong PowerShell version | Open PowerShell 7 (`pwsh`) and check `$PSVersionTable.PSVersion`. |
| Python missing or Microsoft Store opens | Check `Get-Command python.exe -All` and Windows execution aliases. Select Python 3.12 on PATH. |
| Wrong Node.js version or missing npm | Check `node --version` and `npm.cmd --version`. Select Node.js 22 with npm and reopen PowerShell. |
| Missing environment or Python module | On v0.16.0 and later, preview [guided setup](installation.md#guided-setup). For v0.15.0 use [manual setup](installation.md#manual-setup). |
| Project Python not selected | Run `& ./.venv/Scripts/Activate.ps1` from the project root in this shell. |
| Missing `brs`, `bsc` or `jpeg-js`, or `MODULE_NOT_FOUND` | Check for [damaged JavaScript tools](#damaged-javascript-tools). |
| Existing tools conflict or a download failed | Follow [guided setup recovery](#guided-setup-recovery). |
| Missing or linked package files | Run the [package check](installation.md#check-the-package). Only TMDB mode needs the [attribution logo](installation.md#supply-the-attribution-logo). |
| Invalid private settings | Look up the [configuration error code](#configuration-errors). |
| Target hidden in preview | [Review the target privately](configuration.md#review-the-target-privately) on v0.16.0 or later. |
| Offline tests fail | Start with the [first failed check](#reading-offline-check-results). |
| Roku developer slot occupied | Leave the channel installed. Review [device storage risks](roku-setup.md#before-installing). |

### Check the folder and version

In PowerShell 7, run these checks from the extracted or cloned directory.

```powershell
Test-Path ./manifest
Test-Path ./scripts/setup.ps1
Test-Path ./scripts/doctor.ps1
```

If the first result is `False`, open the folder that contains `manifest`. On v0.16.0 and later, all three should return `True`. On the original v0.15.0 tag or ZIP, only the first returns `True`. Use [manual setup](installation.md#manual-setup) for that release. If files are missing from a development checkout, [obtain a fresh copy](installation.md#choose-how-to-obtain-the-source) in a separate directory.

### Configuration errors

On v0.16.0 and later, run `& ./scripts/doctor.ps1 -CheckConfig` after following the [configuration guide](configuration.md). If the file parses, independent field errors appear together. The validator never repairs the file. Keep the contents private.

| Code | Action |
| --- | --- |
| CFG001 / CFG002 | Create the missing private copy or check read access. Use an ordinary file and directory without links. |
| CFG003 / CFG004 / CFG005 | Supply one nonempty JSON object. Check quotes, commas and braces at the reported location when available. |
| CFG006 / CFG008 | Remove duplicate keys and undocumented fields. Check capitalization. Unknown names are hidden. |
| CFG007 | Save as UTF-8. |
| CFG101 / CFG102 | Supply the account as a string of 12 digits, including leading zeros. |
| CFG103 / CFG104 | Supply a lowercase region such as `us-east-1`. |
| CFG105 / CFG106 | Supply a bucket name without a URL prefix. Use 3 to 63 lowercase letters, digits or hyphens. Start and finish with a letter or digit. |
| CFG107 / CFG108 | Start the stack name with a letter. Use up to 64 letters, digits or hyphens. |
| CFG109 | Choose `off`, `tmdb` or `owned`, or omit metadata for `off`. |
| CFG110 | Remove whitespace around the indicated value. |
| CFG201 / CFG203 | Replace placeholder values or the fictional documentation target. |
| CFG202 | Warning only. Confirm the example bucket really is intended before proceeding. |

### Guided setup recovery

Start with `& ./scripts/setup.ps1` on v0.16.0 or later. Keep the checkout private and avoid running two installers at once. Each stage reports completion separately. A later failure leaves completed stages in place.

- **Missing tools.** Check [system requirements](installation.md#system-requirements) and reopen PowerShell 7 after changing PATH.
- **Incompatible Python environment.** Verify that `.venv` uses Python 3.12 with its own pip and no system packages. The installer stops on conflicting pins or linked directories. Use a fresh checkout if the environment is damaged or belongs to another project.
- **Download interrupted.** Check connectivity and registry access. Preview again. If the environment is compatible, rerun with `-Apply` to install missing packages. If verification fails, use a fresh checkout. Setup does not roll back Python package changes.
- **Existing or linked JavaScript tools.** Guided setup stops if `.local/node_modules` is a linked directory or junction, the tools are incompatible, or an existing installation lacks matching `.local/package.json` and `.local/package-lock.json` files. Check for unrelated npm files and local npm configuration. Preserve the directory and any link target. [Use a fresh checkout](installation.md#choose-how-to-obtain-the-source) in a separate folder and preview setup there.

An interrupted installation can leave a temporary `.local/npm-stage-*` folder. Later runs use a new folder. Before removing anything, confirm what it contains and how to recover it.

Never delete the entire `.local` directory to repair a tool installation. It can contain protected credentials and deployment records.

### Python dependency verification on main

The v0.19.0 candidate includes the validator. For v0.18.0 and earlier, use the installation instructions shipped with your version.

Run `python -I -B -S scripts/validate-requirements.py` from the checkout root for a read-only diagnosis. Keep the files from a single reviewed revision together.

| Diagnostic | Recovery |
| --- | --- |
| HP-VAL-001 | Check that the dependency inputs exist and are readable. |
| HP-VAL-002 to HP-VAL-003 | Restore the exact reviewed versions. Ranges belong in the root requirements file only. |
| HP-VAL-004 to HP-VAL-006 | Stop and compare the declared SHA-256 against the reviewed wheel manifest. |
| HP-VAL-007 to HP-VAL-009 | Restore the full package list without duplicates or additions. |
| HP-VAL-010 to HP-VAL-011 | Restore the supported format, binary-only flag and required hash checking. |
| HP-VAL-012 | Restore the reviewed policy, manifest and validator together. |
| HP-VAL-013 | Select CPython 3.12 for Windows x64. Check both PATH and the project interpreter. |
| HP-VAL-014 | Compare both requirements files with the reviewed policy. Check for changed line endings. |

If validation succeeds but pip fails, check connectivity, wheel availability and your interpreter. A matching version in an existing environment does not verify the original download. Stop on a suspected hash mismatch. Never disable hash checks or copy a digest from a failed download into the policy. Keep existing environments intact and retry in a fresh checkout after resolving the cause.

### Damaged JavaScript tools

On v0.16.0 and later, run `& ./scripts/doctor.ps1` from the project root. On a fresh checkout, missing tools are expected. Follow [guided setup](installation.md#guided-setup) to install them. For the original v0.15.0 archive, use [manual setup](installation.md#manual-setup) in a fresh folder.

If tools are already installed, a package manifest or command wrapper can remain after its JavaScript file disappears. Look for a failed `Local tool` line. Paths are relative to `.local/node_modules/`.

| Tool | Required files |
| --- | --- |
| BrightScript interpreter | `.bin/brs.cmd` and `@rokucommunity/brs/bin/cli.js` |
| BrighterScript compiler | `.bin/bsc.cmd` and `brighterscript/dist/cli.js` |
| JPEG library | `jpeg-js/package.json` and `jpeg-js/index.js` |

Setup rejects missing or linked files and directories in place of files. It leaves the existing installation alone. These checks verify file presence and type. They cannot detect every damaged file.

1. Keep the original checkout, including its private configuration, deployment records and protected credentials. Never delete `.local/` to repair tools.
2. [Get a fresh copy](installation.md#choose-how-to-obtain-the-source) in a separate directory. Do not copy `node_modules` or `.venv` from the damaged checkout.
3. Install the tools for your version. On v0.16.0 and later, activate the environment and rerun `& ./scripts/doctor.ps1`. Run `& ./scripts/check.ps1` to exercise the tools before continuing. Recovery testing requires no deployment or device access.

### Reading offline check results

Run [the offline checks](installation.md#run-offline-tests) from the project root. On v0.16.0 and later, each `[PASS]` line confirms a completed step. Look for `All offline checks passed.` and a successful exit. The v0.15.0 archives predate this summary. In those archives, check for three Python suites ending in `OK`, both BrightScript harnesses passing and a successful exit. If the checks stop early, start with the first error. Keep raw output private.

- **Deployment or publication messages.** The tests simulate AWS deployment and TMDB publication. The original v0.15.0 archives print these messages even on success. Newer checks can show them in failure diagnostics. In the offline tests, “private keys” means synthetic media object names. Real preview plans can reveal library filenames. Keep them out of version control.
- **npm deprecation warnings.** The lockfiles from v0.15.0 through v0.18.0 and the v0.19.0 candidate include indirect dependencies on `urix`, `source-map-url`, `source-map-resolve`, `resolve-url` and `lodash.isequal`. If installation succeeds, continue with the offline checks. If npm exits with an error, resolve that error first. Keep the pinned versions when reproducing the preview.
- **Unknown component `Task`.** The offline BrightScript interpreter can warn that it is ignoring the `Task` extension of `MovieApiTask` during carousel and state tests. Check both harness results and the separate BrighterScript validation. These tests do not verify SceneGraph task behavior on a physical Roku.

## Deployment and access

Starting with v0.17.0, the deployment script reports the failed step without printing service exceptions or stack events. Check CloudFormation privately before retrying. A timeout can leave an operation in progress.

| Code | Next step |
| --- | --- |
| AWS101 | Check the active profile, session expiry and permissions for the requested stack operation. |
| AWS102 | Check whether stack creation started, failed or rolled back. Preserve the original credential and deployment record. |
| AWS103 | Check the update and rollback status. Confirm the selected stack matches the saved deployment before another update. |
| AWS104 | Check stack status, local settings, file permissions and the saved endpoint. Deployment may have succeeded even if local verification failed. |

### Other deployment symptoms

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

Starting with v0.17.0, the installer reports recognized errors without copying console lines. A location such as `components/Home.brs(42)` identifies a packaged file and line number when available.

| Code | Next step |
| --- | --- |
| ROKU101 | Check the reported source location for a compilation error and run the [offline checks](../README.md#local-checks). |
| ROKU102 | Check the source and run the offline checks. Record the action that preceded the runtime error. Keep console output private. |
| ROKU103 | Startup could not be confirmed. Inspect the TV, installed build and checksum before retrying. A missing console message alone does not establish installation failure. |

If a network or channel check fails without a code, verify package inputs, API availability and installed state privately. Share the code and sanitized reproduction steps. Omit credentials, media names, signed links and target details.

- **Developer slot occupied.** Inspect the device's installed app. The installer intentionally stops on another package. Use a device with an available slot.
- **Upload timeout.** Check the installed app, checksum and console before retrying. A missed startup message can occur after a successful upload.
- **Unexpected PIN setup after an update.** Stop without choosing a new PIN. Leave the app and developer keys unchanged. Review [registry risks](roku-setup.md#before-installing).
- **PIN storage unavailable or settings could not be read, saved or verified.** The channel stays locked and ignores further PIN entries. Exit and reopen it once. If the error persists or setup appears unexpectedly, stop. Do not reset the registry, reinstall or choose a replacement PIN. Keep the PIN and registry contents private when requesting help.
- **Saved PIN record fails to load on a development build.** Check the source revision against the [upgrade history](hardware-validation.md#upgrade-history). A development build rejected a valid counter type. That finding alone cannot diagnose a storage error on another build.
- **History or ratings missing after an update.** Check the exact title and version before playing anything or voting again. If saved data is still missing, stop to avoid overwriting it. Report the model, OS build, app versions and visible symptom. Omit device identifiers, credentials and registry contents.
- **PIN rejected or locked.** Stop entering digits. Follow the TV prompt and wait for any lockout to expire. Preserve registry data.
- **Network control refused.** Stop automated keys and check [Roku network control](roku-setup.md#optional-playback-checks). A successful query does not establish permission to send keys.
- **Progress advances but playback looks wrong.** Try a known supported file and verify video and audio directly on the TV. A position check cannot establish decoding quality.
- **No resume prompt.** Check the exact version, play past five seconds and pause before leaving. A finished file loses its resume entry.
- **No poster or wrong title.** Filename mode uses title-only cards. Otherwise check the deployed mode, installed build and [TMDB freshness](tmdb-setup.md#preview-matches) or [owned manifest](../scripts/carousel.md). Reopen after publication. Search uses the filename.
- **Audio test interrupted.** Check mute and volume on the TV before another command. Do not repeat a toggle blindly.

### Saved settings diagnostics

These messages first appear in the v0.18.0 preview. A warning may appear after playback closes. If saved data is unexpectedly missing, follow the [recovery guide](registry-recovery.md) before trying playback or changing a rating.

| Code | Displayed message | Recommended action |
| --- | --- | --- |
| REG101 | Storage is unavailable. Reopen the channel. | Reopen once. Stop if the condition persists. |
| REG102 | Playback history could not be read. Progress saving is paused. | Avoid further playback until you have investigated the missing history. |
| REG103 | Watched history could not be read. Watched updates are paused. | Avoid finishing more titles until you verify watched history. |
| REG104 | Ratings could not be read. Rating changes are paused. | Leave ratings unchanged. |
| REG105 | Saved settings use an unsupported format. Updates are paused. | Check the source revision and compatibility with the previous build. |
| REG106 | Progress could not be saved. Check available storage. | Check for storage warnings and verify the previous resume position. |
| REG107 | Watched status could not be saved. Reopen the channel. | Reopen and check watched status for the exact version. |
| REG108 | Your rating could not be saved. Reopen the channel. | Reopen and verify the rating before retrying. |
| REG109 | Saved changes could not be verified. Reopen the channel. | Stop further changes. Reopen once and check which values persisted. |
| REG110 | Device storage is running low. | Watch for further warnings and avoid unnecessary changes. |
| REG111 | Storage is full. Some changes cannot be saved. | Stop operations that add history or ratings. |
| REG112 | Existing settings were found without PIN information. Setup is paused. | Leave the installation and developer keys unchanged. Do not choose a new PIN. |

When storage is full or has [1,024 bytes or less available](architecture.md#storage-capacity), the channel blocks changes that would increase the total length of the saved records. A smaller replacement can still succeed. Reopening the channel alone does not free registry space.

- For a blocked rating or watched update, check the detail message and REG110 or REG111. The capacity check does not trigger REG108 or REG107. Those warnings remain available if a later save fails for another reason.
- For blocked playback progress, REG106 follows the capacity warning after playback closes. Check the previous resume point. Each warning appears at most once per session.

Do not uninstall the channel, reset the registry or perform a factory reset to clear a warning.
