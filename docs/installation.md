# Installation

[Project overview](../README.md) / Installation

Start with the source and offline checks. You can complete these steps without a TV, cloud account or media library.

For the [v0.15.0 developer preview](../CHANGELOG.md), use a fresh checkout. For device testing, choose a Roku with an empty developer slot. If your only Roku has an installation you want to keep, stop after the offline checks. See [registry risks](roku-setup.md#before-installing).

## Set up the tools

Use Windows, PowerShell 7, Git, Python 3.12, Node.js 22 and npm. The Windows wrappers protect saved credentials under the current Windows user. Use a separate checkout for each deployment.

If you already have the source, open PowerShell at the directory containing [manifest](../manifest). Otherwise, once the source is published, clone it with Git.

```powershell
git clone https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
```

From that directory, create a virtual environment and install the Python dependencies and local JavaScript tools.

```powershell
python -m venv .venv
& .\.venv\Scripts\Activate.ps1
python -m pip install --only-binary=:all: -r requirements.txt -c tools/python-pins.txt
& ./scripts/install-tools.ps1
```

The installer copies the npm manifest and lockfile from `tools/` into `.local/` and replaces its `node_modules/` with a clean install. Keep custom npm projects elsewhere.

Reactivate `.venv` when opening a new shell. Run all commands in these guides from the repository root. The wrappers resolve `python` from your active environment.

## Run offline tests

Follow [Local checks](../README.md#local-checks). Expect all three Python suites to finish with `OK`, the carousel and state tests to report success, and the BrightScript validator to exit without errors. These checks use simulated devices and temporary fixtures.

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
    $config = Get-Content -Raw -LiteralPath .local/config.json | ConvertFrom-Json
    if ($config.metadata -eq 'tmdb') { $files += 'images/tmdb.png' }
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
