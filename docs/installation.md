# Installation

[Project overview](../README.md) / Installation

Choose the instructions that match your source. Both paths end with offline tests. You can finish them without a cloud account, media library or Roku.

| Your source | Next step |
| --- | --- |
| v0.19.0 or `main` | [Preview guided setup](#guided-setup) with Python wheel verification. |
| v0.18.0, v0.17.0 or v0.16.0 | [Preview guided setup](#guided-setup) with the earlier installer. |
| v0.15.0 ZIP or release tag | [Check prerequisites](#verify-prerequisites), then use [manual setup](#manual-setup) |
| No checkout yet | [Get the source](#choose-how-to-obtain-the-source) |

## System requirements

| Requirement | Version | Purpose |
| --- | --- | --- |
| Windows | Current supported version | Local development environment |
| PowerShell | 7 | Project scripts |
| Python | 3.12 (CPython x64 for v0.19.0 and `main`) | API and supporting tools |
| Node.js | 22 | BrightScript tests and artwork tools |
| npm | Included with Node.js | JavaScript dependencies |
| Git | Optional for ZIP users | Cloning and contributing |

You need an internet connection to download dependencies. Offline checks require no AWS credentials or Roku. The Windows wrappers protect saved credentials under the current Windows user. Use a separate project directory for each deployment.

## Choose how to obtain the source

If you already have the v0.19.0 source, open its project root and continue to [guided setup](#guided-setup). The ZIP and clone commands below reproduce the [published v0.19.0 preview](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.19.0). Use a fresh directory for each checkout.

The tagged README still uses prepublication wording. If you have already extracted v0.19.0, keep that folder. The [registry safeguards](registry-recovery.md) introduced in v0.18.0 still apply.

### Option A. Download the ZIP

1. Download the [v0.19.0 source ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.19.0.zip) for guided setup. Other versions are available below.
2. In File Explorer, right-click the ZIP and select **Extract All**.
3. Open PowerShell 7 in the extracted folder containing `manifest`, `scripts` and `source`. This is the project root.

Both commands below should return `True`.

```powershell
Test-Path .\manifest
Test-Path .\scripts\check.ps1
```

> Do not upload the downloaded source ZIP to your Roku. The installation tools create a configured package later in the setup process.

| Other downloads | Setup path |
| --- | --- |
| [Development ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/heads/main.zip) | [Guided setup](#guided-setup) for the latest changes |
| [v0.18.0 ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.18.0.zip) | [Guided setup](#guided-setup) for the previous preview |
| [v0.17.0 ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.17.0.zip) | [Guided setup](#guided-setup) for this earlier preview |
| [v0.16.0 ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.16.0.zip) | [Guided setup](#guided-setup) for this earlier preview |
| [v0.15.0 ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.15.0.zip) | [Manual setup](#manual-setup) for the original preview |

### Option B. Clone the v0.19.0 preview

**Recommended for developers who want a reproducible checkout.** Run these commands from the parent directory where you want to keep the project.

```powershell
git clone --branch v0.19.0 --single-branch https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
git describe --tags --exact-match
```

The last command should print `v0.19.0`. Git may display a detached HEAD message because you checked out a release tag. This is expected.

Continue to [guided setup](#guided-setup). For an earlier release, substitute its tag in the clone command and verify that tag in a fresh directory. Use guided setup for `v0.18.0`, `v0.17.0` and `v0.16.0` and [manual setup](#manual-setup) for `v0.15.0`.

### Option C. Clone the development version

**Recommended for developers who want the latest changes.** The `main` branch may include changes since the published release. To contribute, [start with your own fork](../CONTRIBUTING.md#your-first-contribution).

```powershell
git clone https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
```

## Verify prerequisites

On v0.16.0 and later, [guided setup](#guided-setup) checks system prerequisites for you. Use `& ./scripts/doctor.ps1` after installation to check the active Python environment, JavaScript tools and default package files. On a fresh checkout, missing local tools are expected.

For the v0.15.0 archive or a manual installation, run these commands from the project root.

```powershell
$PSVersionTable.PSVersion
python --version
node --version
npm.cmd --version
```

Confirm that the installed versions match the [system requirements](#system-requirements) before continuing.

## Set up the tools

### Guided setup

Use PowerShell 7 on Windows from a trusted checkout. Preview first. This command checks prerequisites, the default package list and local tool versions without installing packages or contacting registries.

```powershell
& ./scripts/setup.ps1
```

Review the plan. `CREATE` includes the Python environment and its packages. `INSTALL` adds dependencies and `REUSE` keeps matching tools. Resolve any failures before continuing. To proceed, run these commands one at a time and stop if a step fails.

```powershell
& ./scripts/setup.ps1 -Apply
& ./.venv/Scripts/Activate.ps1
```

Continue to [Run offline tests](#run-offline-tests). Skip manual setup if you used the installer.

`setup.ps1 -Apply` checks the plan again. It uses the project Python interpreter, the dependency files shipped with your version and the locked npm packages with lifecycle scripts disabled. First installation requires internet access. Package managers may use their normal caches. The installer verifies Python dependency consistency and runs the local diagnostic. Activation is temporary during verification, so activate the environment in your own shell as shown above.

Use `& ./scripts/setup.ps1 -Help` for usage. Exit code 0 means the requested preview or installation succeeded. Exit code 1 indicates a failure. A successful preview does not guarantee that downloads will succeed. See [installer recovery](troubleshooting.md#guided-setup-recovery) for conflicts or interrupted downloads.

v0.19.0 is the first published preview with hash-verified Python installation. In this version and on `main`, both preview and Apply validate the reviewed pins, direct requirements, wheel manifest and hashes before environment creation. Preview works offline. Apply checks again before using pip and stops on drift. Only the 11 reviewed packages are requested. The helper uses isolated pip with binary wheels and SHA-256 verification for missing packages. It checks dependency consistency and the installed inventory, retaining unrelated packages. Reuse checks versions only. Use a fresh checkout and environment to verify all wheel downloads.

### Manual setup

Use the following commands for v0.19.0 and `main` with Windows x64 CPython 3.12. For the v0.15.0 through v0.18.0 archives and tags, use the instructions shipped with that version. Those versions use `python -m pip install --only-binary=:all: -r requirements.txt -c tools/requirements.txt` in the activated environment instead of the new helper.

From the project root, run each command separately and stop if it fails. Use a fresh checkout if you already have an incompatible environment. The helper requires the checkout's own isolated `.venv` and runs the same validation as guided setup. It disables pip configuration files for this operation. Do not bypass validation if a download fails.

```powershell
python -m venv .venv
& .\.venv\Scripts\Activate.ps1
python -I -B -S scripts/install-python.py
& ./scripts/install-tools.ps1
```

The npm helper uses the manifest and lockfile in `tools/`. On v0.16.0 and later, it reuses matching tools in `.local/` and stops on conflicts. The original v0.15.0 helper replaces `.local/node_modules/`. Keep custom npm projects elsewhere.

Reactivate `.venv` when opening a new shell. Run all commands in these guides from the repository root. The wrappers resolve `python` from your active environment.

## Run offline tests

With the virtual environment active, run the [local checks](../README.md#local-checks).

```powershell
& ./scripts/check.ps1
```

On v0.16.0 and later, expect exit code 0 and `All offline checks passed.` The original v0.15.0 archive reports three Python suites ending in `OK`, both BrightScript harnesses passing and successful compiler validation. See [how to read the results](troubleshooting.md#reading-offline-check-results).

> **You can stop here.** You can develop and contribute after these checks pass. The rest of this guide is for operators preparing a media service. If your only Roku has a channel you rely on, leave it installed. See [device storage risks](roku-setup.md#before-installing).

Before choosing a device, review the [hardware test results](hardware-validation.md). The offline checks cannot verify installation, playback or saved data on your Roku.

## Command reference

Run commands from the project root in PowerShell 7. This table describes v0.16.0 and later. The original v0.15.0 archive uses manual setup and displays target details in its plain deployment preview.

| Command | Purpose | Effect |
| --- | --- | --- |
| `./scripts/setup.ps1 -Help` | Show installer options | Read-only |
| `./scripts/setup.ps1` | Preview local dependencies | Read-only |
| `./scripts/setup.ps1 -Apply` | Install and verify tools | Local writes and package downloads |
| `./scripts/doctor.ps1` | Check development readiness | Read-only |
| `./scripts/doctor.ps1 -CheckConfig` | Also check private settings | Read-only |
| `./scripts/check.ps1` | Run offline tests | Local test files and temporary fixtures |
| `./scripts/deploy-api.ps1` | Check configuration alone | Read-only, hides target values |
| `./scripts/deploy-api.ps1 -ShowTarget` | Review the intended target privately | Read-only, sensitive output |

## From local checks to live operation

| Stage | What you need | Potential AWS charges |
| --- | --- | --- |
| Development, tests and local configuration checks | Your PC and internet for initial downloads | None |
| Storage and live API deployment | AWS account and authorized credentials | Yes |
| Physical playback verification | Configured service and a dedicated test Roku | Yes, including data transfer |

Keep `.local/` private. Never publish your configured package. Review the [configuration guide](configuration.md) before choosing artwork or preparing a deployment.

## Supply the attribution logo

**Skip this section for off and owned modes.** Only the opt-in TMDB package requires an operator-supplied logo. See [metadata modes](configuration.md#metadata-modes).

1. Review the [TMDB logo guidelines](https://www.themoviedb.org/about/logos-attribution). Choose the approved short horizontal blue and green TMDB mark.
2. Export the unmodified artwork as a transparent PNG at 300 × 39 pixels, preserving its proportions, orientation and colors. Use a local vector graphics editor if needed.
3. Save it as `images/tmdb.png`. The repository ignores this exact file. Keep it out of commits and verify the logo and attribution on your TV under **Settings > Credits**.

If you cannot supply the mark under the applicable terms, keep metadata off. See [third-party notices](../THIRD_PARTY_NOTICES.md).

## Check the package

Run this read-only check against [the package list](../scripts/package-files.txt). It prints relative file names and a count.

```powershell
$files = @(Get-Content -LiteralPath scripts/package-files.txt)
if (Test-Path -LiteralPath .local/config.json) {
    if (Test-Path -LiteralPath scripts/config_validation.py) {
        $mode = & python -I -B -S scripts/config_validation.py --mode
        if ($LASTEXITCODE) { throw 'Check your configuration.' }
    } else {
        # Original v0.15.0 archive
        $mode = (Get-Content -Raw -LiteralPath .local/config.json | ConvertFrom-Json).metadata
    }
    if ($mode -eq 'tmdb') { $files += 'images/tmdb.png' }
}
$missing = @($files | Where-Object {
    -not (Test-Path -LiteralPath $_ -PathType Leaf)
})
$missing
"Missing package files: $($missing.Count)"
```

Expect zero missing files in a clean checkout. Repeat after choosing a mode. Resolve any missing files before deployment. The sideloader also rejects linked or invalid paths.

## Continue when ready

1. [Configure the target](configuration.md) with the intended account, bucket, region and stack.
2. [Prepare the library and deploy](aws-setup.md). The first live deployment creates billable resources. Verify the API with a playable file.
3. If enabled, prepare [plain TMDB metadata](tmdb-setup.md) or [authorized carousel images](../scripts/carousel.md).
4. [Install and verify on Roku](roku-setup.md). Build locally for your own deployment. The generated package contains a credential.

See [troubleshooting](troubleshooting.md) if a step fails.
