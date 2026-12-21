# Installation

[Project overview](../README.md) / Installation

Start with the source and offline checks. You can complete these steps without a TV, cloud account or media library.

For the [v0.15.0 developer preview](../CHANGELOG.md), start with a fresh copy of the source. For device testing, choose a Roku with an empty developer slot. If your only Roku has an installation you want to keep, stop after the offline checks. See [registry risks](roku-setup.md#before-installing).

## System requirements

| Requirement | Version | Purpose |
| --- | --- | --- |
| Windows | Current supported version | Local development environment |
| PowerShell | 7 | Project scripts |
| Python | 3.12 | API and supporting tools |
| Node.js | 22 | BrightScript tests and artwork tools |
| npm | Included with Node.js | JavaScript dependencies |
| Git | Optional for ZIP users | Cloning and contributing |

You need an internet connection to download dependencies. Offline checks require no AWS credentials or Roku. The Windows wrappers protect saved credentials under the current Windows user. Use a separate project directory for each deployment.

## Choose how to obtain the source

If you already have the source, open PowerShell 7 in the directory containing [manifest](../manifest) and [verify prerequisites](#verify-prerequisites). Otherwise, choose one option below.

### Option A. Download the ZIP

**Recommended for first-time users.**

1. [Download the v0.15.0 source ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.15.0.zip).
2. Open File Explorer and locate the downloaded ZIP.
3. Right-click the ZIP and select **Extract All**. Choose a new folder.
4. Open the extracted `signal-and-imagination-roku-0.15.0` directory.
5. Confirm it contains `manifest`, `README.md`, `components`, `scripts` and `source`.
6. Open PowerShell 7 in that directory.

Both commands below should return `True`.

```powershell
Test-Path .\manifest
Test-Path .\scripts\check.ps1
```

> Do not upload the downloaded source ZIP to your Roku. The installation tools create a configured package later in the setup process.

### Option B. Clone the published version

**Recommended for developers who want a reproducible checkout.** Run these commands from the parent directory where you want to keep the project.

```powershell
git clone --branch v0.15.0 --single-branch https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
git describe --tags --exact-match
```

The last command should print `v0.15.0`. Git may display a detached HEAD message because you checked out a release tag. This is expected.

### Option C. Clone the development version

**Recommended for developers who want the latest changes.** The `main` branch may include changes since the published release. To contribute, [start with your own fork](../CONTRIBUTING.md#your-first-contribution).

```powershell
git clone https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
```

## Verify prerequisites

On the development branch, run `& ./scripts/doctor.ps1` from the project root for a read-only check. Expect missing local tools on a fresh checkout. Follow the setup steps below, activate the project environment and run the command again. Exit code 0 means the prerequisites were detected. Exit code 1 means a required check failed.

The diagnostic checks tool versions, npm availability, Python module discovery, local JavaScript tool files and the default package list. It skips deployment settings and optional artwork. Run the offline tests to verify that the tools work together.

For the v0.15.0 archive or tag, use the manual checks below. These also work on the development branch.

```powershell
$PSVersionTable.PSVersion
python --version
node --version
npm.cmd --version
```

Confirm that the installed versions match the [system requirements](#system-requirements) before continuing.

## Set up the tools

### Guided setup on the development branch

Use PowerShell 7 on Windows from a trusted checkout. Preview first. This command checks prerequisites, the default package list and local tool versions without installing packages or contacting registries.

```powershell
& ./scripts/setup.ps1
```

Review the plan. `CREATE` includes the Python environment and its packages. `INSTALL` adds dependencies and `REUSE` keeps matching tools. Resolve any failures before continuing. To proceed, run these commands one at a time and stop if a step fails.

```powershell
& ./scripts/setup.ps1 -Apply
& .\.venv\Scripts\Activate.ps1
& ./scripts/check.ps1
```

Apply checks the plan again. It uses the project Python interpreter, the existing requirements and constraints, and the locked npm packages with lifecycle scripts disabled. First installation requires internet access. Package managers may use their normal caches. The installer verifies Python dependency consistency and runs the local diagnostic. Activation is temporary during verification, so activate the environment in your own shell as shown above.

Use `& ./scripts/setup.ps1 -Help` for usage. Exit code 0 means the requested preview or installation succeeded. Exit code 1 indicates a failure. A successful preview does not guarantee that downloads will succeed. See [installer recovery](troubleshooting.md#guided-setup-recovery) for conflicts or interrupted downloads.

### Manual setup

Use this path for the v0.15.0 archive or tag, or to run each installation step yourself.

From the project root, create a virtual environment and install the Python dependencies and local JavaScript tools.

```powershell
python -m venv .venv
& .\.venv\Scripts\Activate.ps1
python -m pip install --only-binary=:all: -r requirements.txt -c tools/requirements.txt
& ./scripts/install-tools.ps1
```

The npm helper uses the manifest and lockfile in `tools/`. On the development branch, it reuses matching tools in `.local/` and stops on conflicts. The original v0.15.0 helper replaces `.local/node_modules/`. Keep custom npm projects elsewhere.

Reactivate `.venv` when opening a new shell. Run all commands in these guides from the repository root. The wrappers resolve `python` from your active environment.

## Run offline tests

With the virtual environment active, run the [local checks](../README.md#local-checks).

```powershell
& ./scripts/check.ps1
```

A successful run includes Python suites ending in `OK`, passing carousel and device-state tests, and BrightScript validation without errors. The Python tests also verify the default package in memory. These checks use simulated devices and temporary fixtures.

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
