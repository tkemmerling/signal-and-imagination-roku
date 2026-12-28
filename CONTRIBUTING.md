# Contributing

Start with the [source map](AGENTS.md#source-map) and [local setup](docs/installation.md). Use a focused branch and keep the change small enough to review.

## Your first contribution

Documentation improvements, bug reports, accessibility suggestions and automated tests are welcome. Start with a small, focused change.

### Step 1. Fork the repository

Sign in to GitHub, open [Signal and Imagination](https://github.com/tkemmerling/signal-and-imagination-roku), select **Fork** and create the fork under your account.

### Step 2. Clone your fork

Replace `YOUR-USERNAME` with your GitHub username. Run these commands from a directory where the project folder does not already exist.

```powershell
git clone https://github.com/YOUR-USERNAME/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
git remote add upstream https://github.com/tkemmerling/signal-and-imagination-roku.git
git remote -v
```

Check that `origin` points to your fork and `upstream` points to the original project.

### Step 3. Create a working branch

Choose a branch name that describes your change. This example uses a documentation update.

```powershell
git switch -c docs/improve-installation
```

### Step 4. Make and test your changes

Start from your development branch in PowerShell 7. From the folder containing `manifest`, [preview the installation](docs/installation.md#guided-setup).

```powershell
& ./scripts/setup.ps1
```

Review the plan before installing. Run these commands one at a time. Stop at the first error and consult [troubleshooting](docs/troubleshooting.md).

```powershell
& ./scripts/setup.ps1 -Apply
& ./.venv/Scripts/Activate.ps1
& ./scripts/doctor.ps1
& ./scripts/check.ps1
```

Confirm the checks pass before editing. No AWS account, private settings or Roku is needed for these checks. Make your change, then run `& ./scripts/check.ps1` again. For documentation changes, verify links, examples and affected commands using synthetic data. Keep live deployment and device operations out of offline tests.

### Step 5. Review and commit

Stage only the files you intend to contribute. Replace the example path with the file you edited.

```powershell
git add docs/installation.md
git diff --cached
git diff --cached --check
```

Review the staged changes for private information. Check your Git author email before committing if you want to keep your personal address private. Adapt the commit message and branch name to your change.

```powershell
git commit -m "Improve installation instructions"
git push -u origin docs/improve-installation
```

### Step 6. Open a pull request

1. Open your fork on GitHub and select **Compare & pull request**.
2. Choose `tkemmerling/signal-and-imagination-roku` and `main` as the base repository and branch. Confirm your fork and working branch are the source.
3. Describe the problem, proposed change and tests completed. Identify anything still unverified.
4. Review the [submission checklist](#before-submitting) and submit the pull request.

Automated checks on pull requests from outside contributors require maintainer approval before running.

## Protect your privacy

Keep the following out of commits, issues and pull requests.

- PINs and Roku developer passwords
- AWS credentials and account identifiers
- API tokens and signed media URLs
- Personal media filenames and library inventories
- Device captures containing private information
- Configured Roku packages
- Local configuration and deployment records

Use the [private vulnerability reporting form](https://github.com/tkemmerling/signal-and-imagination-roku/security/advisories/new) for security concerns.

## Updating dependencies

When updating dependencies, review the Python constraints in [tools/requirements.txt](tools/requirements.txt) and the [npm lockfile](tools/package-lock.json). Refresh the lockfile with `npm.cmd install --prefix tools --package-lock-only --ignore-scripts` after editing the npm manifest. For every dependency update, [install the tools](docs/installation.md#set-up-the-tools) in a clean checkout, run the [offline checks](README.md#local-checks) and require both CI checks, including the dependency audits, to pass.

### Reviewing Python wheels on main

The v0.19.0 candidate uses this workflow for guided setup, manual installation and CI. When reproducing a published preview through v0.18.0, use its own installation guide.

1. Review the direct ranges and the full dependency graph for Windows x64 CPython 3.12, including transitive dependencies. Keep one exact pin per package in `tools/requirements.txt`. The installer uses the reviewed complete list with automatic dependency resolution disabled.
2. Review each selected wheel's compatibility, origin, release status, filename, byte count and SHA-256. Verify the downloaded bytes independently. Keep wheels and package-manager logs out of Git. Update [wheel metadata](tools/wheel-manifest.json) and the [hashed list](tools/requirements-hashed.txt) together. Use canonical names, exact numeric versions and one lowercase SHA-256 per line.
3. Review the target and package count in [the policy](tools/validation-policy.json). Set `direct_sha256`, `pins_sha256` and `manifest_sha256` from the exact bytes of `requirements.txt`, `tools/requirements.txt` and `tools/wheel-manifest.json`, respectively. Use LF as specified in `.gitattributes`. Compute lowercase SHA-256 with `(Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash.ToLowerInvariant()`.
4. After reviewing those changes, set `POLICY_SHA256` in [the validator](scripts/validate-requirements.py) to the policy file's digest. Review all changes together. This chain detects drift and relies on trusted review of the validator itself. Do not regenerate fingerprints just to silence a failure.
5. Run `python -I -B -S scripts/validate-requirements.py` and `python -I -B -S scripts/test-requirements.py`. Keep the negative tests meaningful as versions change. Exercise a clean install, reuse, the full offline suite and both CI checks. Include drift corrections with automated update proposals.

If adoption fails, revert the integration in a reviewed change covering guided setup, manual instructions, CI and tests together. Preserve the existing checkout and operator data. Verify the prior binary-only constraints workflow, npm lockfile, override and audits in a separate clean environment. Reverting source does not undo environment changes.

### Automated updates

Dependabot checks Python, npm and GitHub Actions weekly. Keep the Python pins compatible with the [direct requirements](requirements.txt). Check related AWS SDK pins together. Review the versions of pip-audit, Actionlint and Gitleaks in the [workflow](.github/workflows/ci.yml) separately. Verify upstream checksums before updating scanner downloads.

### Why the preview keeps five deprecated npm packages

The [pinned tools](tools/package.json) pass the offline checks with the current lockfile. Both tools below still use deprecated packages indirectly. Keep the warnings visible so contributors can spot new ones. Forcing replacements just to silence npm could change file matching or workspace comparisons.

- `@rokucommunity/brs` uses `nanomatch`, which pulls in `snapdragon`. That brings in `source-map-resolve` and its dependencies `source-map-url`, `resolve-url` and `urix`. These last four packages account for four warnings.
- BrighterScript uses `lodash.isequal` to compare workspace configurations in its language server. This accounts for the fifth warning.

**Keep the `decode-uri-component` override at `0.5.1`.** The locked `source-map-resolve` requests `^0.2.0`, which excludes the fix for [GHSA-qr28-fpjm-wq7f](https://github.com/advisories/GHSA-qr28-fpjm-wq7f). Remove the override only after verifying that the dependency disappears or every copy resolves to a patched version without it.

Before replacing either tool or changing the override, review the lockfile diff and [third-party notices](THIRD_PARTY_NOTICES.md). Check the behavior affected by the proposed change.

- For a replacement matcher, test synthetic filenames covering case, duplicates, wildcards and leading `!`.
- For an equality change, verify that the language server detects changed workspace settings and ignores unchanged ones.

## Before submitting

1. Run the [offline checks](README.md#local-checks). For a documentation change, check links, examples and the affected commands.
2. Describe the user-visible change, the tests run and anything still unverified. Distinguish compilation, simulated playback, installation and actual TV results.
3. For UI work, check small collections, direction reversals, focus, search, scrolling and alternate versions. Use a demonstration library and only artwork you have permission to share.
4. For API work, cover authorization, invalid keys, pagination, collection filters, missing metadata and both playback formats with isolated fixtures.
5. Inspect `git diff --cached` and `git diff --cached --check`. Review any new package paths in [the allowlist](scripts/package-files.txt). Exclude local credentials, caches, captures and generated packages.

Keep the [manifest](manifest) and README version aligned for app releases. Documentation-only changes need no version bump. Preserve the PIN gate, the exact video keys used for local state and read-only runtime permissions.

For ordinary bugs, include the build, reproduction steps, expected behavior and observed result using synthetic examples. Follow [security guidance](SECURITY.md) for sensitive issues.

## Rights and provenance

Identify the source, author, license and permitted uses of proposed artwork or bundled code. Include applicable copyright notices and update [third-party notices](THIRD_PARTY_NOTICES.md). Keep the operator-supplied TMDB logo, downloaded content and generated textures out of commits. Contributions intended for Apache 2.0 distribution must carry the necessary rights.
