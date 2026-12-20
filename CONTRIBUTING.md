# Contributing

Start with the [source map](AGENTS.md#source-map) and [local setup](docs/installation.md). Use a focused branch and keep the change small enough to review.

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
