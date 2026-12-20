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

Follow the [setup instructions](docs/installation.md#verify-prerequisites) in your existing clone. Make your change and run the offline checks. For documentation changes, verify links, examples and affected commands.

```powershell
& ./scripts/check.ps1
```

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

When updating dependencies, review the Python constraints in [tools/requirements.txt](tools/requirements.txt) and the [npm lockfile](tools/package-lock.json). Refresh the lockfile with `npm.cmd install --prefix tools --package-lock-only --ignore-scripts` after editing the manifest. Keep the decode-uri-component override until the interpreter dependency tree resolves to a patched version on its own. Reinstall in a clean checkout and rerun the checks.

Dependabot checks Python, npm and GitHub Actions weekly. Keep the Python pins compatible with the [direct requirements](requirements.txt). Check related AWS SDK pins together. Review the versions of pip-audit, Actionlint and Gitleaks in the [workflow](.github/workflows/ci.yml) separately. Verify upstream checksums before updating scanner downloads.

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
