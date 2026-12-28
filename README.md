# Signal and Imagination

[![Project checks](https://github.com/tkemmerling/signal-and-imagination-roku/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tkemmerling/signal-and-imagination-roku/actions/workflows/ci.yml)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-17635e)](LICENSE)
[![Platform: Roku](https://img.shields.io/badge/platform-Roku-662D91)](docs/roku-setup.md)

Stream your own videos from a private Amazon S3 bucket to Roku. Browse a carousel by collection, jump to a letter or search filenames. Pick a version, rate it and resume that same file later.

## v0.19.0 Developer Preview candidate

This source-only candidate adds [offline artwork previews](scripts/carousel.md), verifies hashes when installing Python wheels and includes an [independent Roku testing guide](docs/independent-testing.md). [Read the candidate notes](CHANGELOG.md#v0190-developer-preview-candidate).

**v0.19.0 is unpublished.** If your checkout contains [build 0.19.0](manifest), [preview setup](#2-preview-setup) from its root. For the latest published source, use the v0.18.0 links below.

## v0.18.0 Developer Preview

Signal and Imagination v0.18.0 checks saved playback progress, watched history and ratings. It verifies writes, warns when storage runs low and pauses updates to unreadable records. If you see an unexpected PIN setup prompt, stop before entering digits and read the [recovery guide](docs/registry-recovery.md). [See what changed](CHANGELOG.md#v0180-developer-preview).

Already have the v0.18.0 source? Open the folder containing `manifest` and [preview setup](#2-preview-setup).

**[Download the v0.18.0 source ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.18.0.zip)** · [Installation guide](docs/installation.md) · [v0.18.0 release notes](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.18.0) · [Roadmap](ROADMAP.md)

**The download contains source code.** You must configure and build your own channel before installing it on a Roku.

> **Start with the offline checks.** Private builds demonstrated live streaming, artwork rendering and playback recovery on one Roku TV. Resume positions and ratings survived an app relaunch and a TV restart. Fresh installation of the unmodified v0.18.0 preview and the v0.19.0 candidate remains unverified. See the [hardware results and limitations](docs/hardware-validation.md). Use a dedicated test Roku with an empty developer slot. If you rely on an existing channel, leave it installed. An upgrade could cost you access to your PIN, playback history and ratings.

![A radio telescope sends a golden signal to a whale filled with mountains and a winding river](images/splash-hd.jpg)

## Quick Start

Run the development checks on a Windows PC. You can work on the code without AWS credentials, a media library or a Roku.

### Choose your version

| Source | Setup path |
| --- | --- |
| **[v0.18.0 Developer Preview](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.18.0)** | Recommended for first-time users. Follow the guided steps below. |
| [Development branch](https://github.com/tkemmerling/signal-and-imagination-roku/tree/main) | For the latest changes or contributions, [clone `main`](docs/installation.md#option-c-clone-the-development-version) and continue to step 2. |
| [v0.17.0 Developer Preview](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.17.0) | Use [guided setup](docs/installation.md#guided-setup) to reproduce the previous preview. |
| [v0.16.0 Developer Preview](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.16.0) | Use [guided setup](docs/installation.md#guided-setup) to reproduce this earlier preview. |
| [v0.15.0 Developer Preview](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.15.0) | Use [manual setup](docs/installation.md#manual-setup) for this earlier release. |

**Requirements.** Use Windows, PowerShell 7, CPython 3.12 x64 and Node.js 22 with npm. In the v0.19.0 candidate and on `main`, setup validates Python dependencies offline and checks hashes when installing missing wheels. You need internet access for downloads. Git is optional for ZIP users.

### 1. Get the source

[Download the v0.18.0 source ZIP](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.18.0.zip) and [extract it](docs/installation.md#option-a-download-the-zip), or clone the release with Git.

```powershell
git clone --branch v0.18.0 --single-branch https://github.com/tkemmerling/signal-and-imagination-roku.git
Set-Location signal-and-imagination-roku
git describe --tags --exact-match
```

The last command should print `v0.18.0`. A detached HEAD message is normal when cloning a release tag.

### 2. Preview setup

In PowerShell 7, open the folder containing `manifest`. Run the preview and review what it would create, install or reuse. It makes no changes.

```powershell
& ./scripts/setup.ps1
```

### 3. Install the tools

If the plan looks right, install the local dependencies. Stop if any step fails and see [troubleshooting](docs/troubleshooting.md).

```powershell
& ./scripts/setup.ps1 -Apply
```

### 4. Activate the Python environment

Repeat this step each time you open a new PowerShell session.

```powershell
& .\.venv\Scripts\Activate.ps1
```

### 5. Verify the installation

```powershell
& ./scripts/check.ps1
```

Look for a successful exit and these final lines.

```text
All offline checks passed.
Physical Roku testing and cloud deployment were skipped.
```

**You can stop here.** Your development environment is ready. The [local checks](#local-checks) simulate device state and cloud services. They cannot confirm TV rendering, audio or playback on hardware.

## What would you like to do next?

| Goal | Guide |
| --- | --- |
| Understand how video reaches the Roku | [Architecture](docs/architecture.md) |
| Check local tools or resolve a failure | [Command reference](docs/installation.md#command-reference) · [Troubleshooting](docs/troubleshooting.md) |
| Configure a private library | [Configuration](docs/configuration.md) · [Validate settings](docs/configuration.md#verify-the-target-locally) |
| Prepare storage and deploy the API | [AWS setup](docs/aws-setup.md) |
| Add optional artwork | [TMDB posters](docs/tmdb-setup.md) · [Authorized carousel artwork](scripts/carousel.md) |
| Protect saved settings and investigate missing history | [Saved settings and recovery](docs/registry-recovery.md) |
| Verify playback on a dedicated device | [Roku setup](docs/roku-setup.md#before-installing) |
| Help improve the project | [Contributing](CONTRIBUTING.md) · [Roadmap](ROADMAP.md) · [Report a vulnerability](SECURITY.md) |

## Operating your own channel

**Watch your own videos.** You need a private S3 bucket, the authenticated API and a Roku in developer mode. AWS charges may apply. The six-digit PIN gates the interface. The API uses a separate device credential to issue temporary links, and video streams directly from S3. Your PIN record, progress and ratings stay on the Roku.

Filename browsing works without TMDB. If you want posters, choose an [artwork mode](docs/configuration.md#metadata-modes) before deploying.

Keep `.local/` private. Never share a configured channel ZIP. It contains your device credential.

## Local checks

From the repository root, with the Python environment active, run the following command in PowerShell 7.

```powershell
& ./scripts/check.ps1
```

This runs syntax checks, Python suites including setup and [diagnostic privacy checks](scripts/test-diagnostics.py), the carousel and device-state tests, and BrighterScript validation. It builds the default package in memory with fake settings and compares the contents to the checkout. The state tests simulate PIN lockout, playback checkpoints, resume, watched status and ratings.

The playback tests call the local API handler with a fake signer and clock. They model a transfer that continues across link expiration and new requests that fail after the link or signing credentials expire. No media service is contacted.

The BrightScript tests check that Resume and Start over request a new link for the selected version. A player error returns to the library without an automatic retry. Reopening the movie can resume from the last saved checkpoint, so recent progress may be lost. These tests simulate player events and cannot establish when a Roku opens a new connection during a seek.

If a library refresh fails, the previous movies and collections stay available. Press OK to repeat the failed load, search or playback request. Back dismisses the prompt or exits if there is no loaded library. A playback request retry asks for a new link for the same version and start position. Errors after the player starts still return to browsing.

After a failed or canceled library refresh, you can browse saved results for 60 seconds without triggering another automatic refresh. The minute starts again if you dismiss the refresh error with Back. OK on the retry prompt and new searches still work immediately. A successful library load resets the usual 50-minute refresh interval.

Run `./scripts/test-scene.ps1` for the SceneGraph checks alone. They exercise startup, unlock, pagination, cancellation, late results, search, retry and playback using synthetic Task events. SG-26 and SG-27 each run multiple malformed responses. A failed assertion or unexpected interpreter output fails the suite. Only case IDs and fixed labels are reported.

The offline interpreter ignores Task inheritance. These checks substitute nodes, configuration, time and rendering. They verify application decisions and focus requests. Use a physical Roku to verify actual Task scheduling, focus, rendering and playback.

Before a release, follow the [release checklist](docs/release-checks.md). TV rendering, actual device storage and live playback require separate verification.

[GitHub Actions](.github/workflows/ci.yml) runs the same checks on Windows for pushes, pull requests and manual runs. It also checks workflow syntax, scans fetched Git history for secrets with redacted output and audits dependencies against public advisory databases. These extra steps require network access. The workflow has read-only repository access and no deployment step.

## Remote controls

| Where | Remote | Action |
| --- | --- | --- |
| Posters | Left / Right | Browse one title at a time, wrapping at the ends |
| Posters or alphabet | Rewind / Fast Forward | Jump seven titles or seven alphabet positions |
| Posters | Up | Focus the alphabet |
| Alphabet | Left / Right | Filter immediately by All, # or A through Z |
| Alphabet | OK / Down | Return to the filtered carousel |
| Alphabet outside search | Up | Focus the collection selector |
| Collections | Left / Right, then OK | Change collection and return to its posters |
| Posters | OK / Play | Open details / go directly to playback |
| Details on Play or Resume | Left / Right | Switch versions when available. Otherwise Right focuses thumbs up |
| Details | Down | Focus thumbs up from Play or Resume |
| Rating buttons | Left / Right, OK | Move between buttons and toggle the selected rating |
| Rating buttons | Up | Return to Play or Resume |
| Details | Play or OK on Play / Resume | Play or choose Resume, Start over or Cancel |
| Browsing or details | Tap `*` once | Open Search after the double-press window |
| Browsing or details | Tap `*` twice within 0.65 seconds | Open Settings. Press OK for Credits |
| Playback | Back | Save eligible progress and return to browsing |

On the carousel, Back clears the letter filter first, then exits search if active. With neither active it can exit the channel. The alphabet uses the displayed title. Search matches words or parts of words in the filename without its extension, ignoring case and accents. A TMDB title can differ from the searchable filename.

## Help validate the developer preview

Private builds demonstrated live streaming, playback recovery, ratings and saved-state persistence on one development TV. Fresh installation of the unmodified public release remains unverified.

If you have an authorized test Roku with an empty developer slot, follow the [independent testing guide](docs/independent-testing.md) and submit a [hardware test report](docs/hardware-test-report.md) on [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13). Leave existing installations and valuable device settings untouched.

## Issues and feature requests

Search [existing issues](https://github.com/tkemmerling/signal-and-imagination-roku/issues) before opening a new one. Include the build or commit, steps to reproduce a problem and the result you expected. For a feature, describe what you want to accomplish and how you would verify it.

| I want to | Where to go |
| --- | --- |
| Report a problem | [Bug report](https://github.com/tkemmerling/signal-and-imagination-roku/issues/new?template=bug_report.yml) |
| Suggest a change | [Feature request](https://github.com/tkemmerling/signal-and-imagination-roku/issues/new?template=feature_request.yml) |
| Request testing or maintenance | [Choose an issue form](https://github.com/tkemmerling/signal-and-imagination-roku/issues/new/choose) |
| Follow development | [Development Board](https://github.com/users/tkemmerling/projects/2/views/1) |
| Review planned releases | [Milestones](https://github.com/tkemmerling/signal-and-imagination-roku/milestones) and [roadmap](ROADMAP.md) |
| Contribute code | [Contributing guide](CONTRIBUTING.md) |

We track work in GitHub Issues. The project board shows progress through **Backlog → Planned → In Progress → Testing → In Review → Done**. Milestones group work by target release. An issue can stay open after a pull request merges if it still needs physical testing.

Use synthetic examples. Keep PINs, passwords, tokens, signed links, device identifiers, private media names, raw logs and configured channel ZIPs out of public posts. [Report security concerns privately](SECURITY.md).

## Project information

See the manifest for [Build 0.19.0](manifest), the [change log](CHANGELOG.md), [contribution guide](CONTRIBUTING.md) and [security guidance](SECURITY.md). The [artwork gallery](docs/screenshots/README.md) shows the included channel graphics.

## License

Copyright 2026 Todd Kemmerling. The original code, documentation and 22 tracked graphics are licensed under [Apache 2.0](LICENSE). See [NOTICE](NOTICE) and [third-party notices](THIRD_PARTY_NOTICES.md) for the scope, separately installed tools and TMDB exclusions.
