# Signal and Imagination

[![Project checks](https://github.com/tkemmerling/signal-and-imagination-roku/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tkemmerling/signal-and-imagination-roku/actions/workflows/ci.yml)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-17635e)](LICENSE)
[![Platform: Roku](https://img.shields.io/badge/platform-Roku-662D91)](docs/roku-setup.md)

Stream your own videos from a private Amazon S3 bucket to Roku. Browse a carousel by collection, jump to a letter or search filenames. Pick a version, rate it and resume that same file later.

## v0.15.0 Developer Preview

**[Download source code (ZIP)](https://github.com/tkemmerling/signal-and-imagination-roku/archive/refs/tags/v0.15.0.zip)** · [Installation guide](docs/installation.md) · [Release notes](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.15.0) · [Roadmap](ROADMAP.md)

**New to the project?** Download the source ZIP and follow the installation guide. You can run the offline checks without AWS credentials, a media library or a Roku.

**The download contains source code.** You must configure and build your own channel before installing it on a Roku.

> **Start with the offline checks.** This preview has not been tested on a physical Roku. Use an empty developer slot for a fresh install. If you rely on an existing channel, leave it installed. An upgrade could cost you access to your PIN, playback history and ratings.

![A radio telescope sends a golden signal to a whale filled with mountains and a winding river](images/splash-hd.jpg)

## Start here

**Try the project on a PC.** You need Windows, PowerShell 7, Python 3.12 and Node.js 22 with npm. Git is optional if you download the ZIP. [Install the tools](docs/installation.md#set-up-the-tools), then run the [local checks](#local-checks).

**Watch your own videos.** You need a private S3 bucket, the authenticated API and a Roku in developer mode. AWS charges may apply. The six-digit PIN gates the interface. The API uses a separate device credential to issue temporary links, and video streams directly from S3. Your PIN record, progress and ratings stay on the Roku.

Filename browsing works without TMDB. If you want posters, choose an [artwork mode](docs/configuration.md#metadata-modes) before deploying.

| Step | Guide |
| --- | --- |
| 1. See how the Roku, API and bucket work together | [Architecture](docs/architecture.md) |
| 2. Choose a deployment target and protect local settings | [Configuration](docs/configuration.md) |
| 3. Prepare a private library and deploy the API | [AWS setup](docs/aws-setup.md) |
| 4. Optionally add artwork | [TMDB images](docs/tmdb-setup.md) or [authorized carousel textures](scripts/carousel.md) |
| 5. Install on a test Roku and check playback | [Roku setup](docs/roku-setup.md) |

If a step fails, see [troubleshooting](docs/troubleshooting.md). Never share a configured channel ZIP. It contains your device credential.

## Local checks

On the development branch, preview [guided setup](docs/installation.md#guided-setup-on-the-development-branch) with `& ./scripts/setup.ps1`. Add `-Apply` to install the local tools. For the v0.15.0 download, use [manual setup](docs/installation.md#set-up-the-tools).

From the repository root, with the Python environment active, run the following command in PowerShell 7.

```powershell
& ./scripts/check.ps1
```

This runs syntax checks, Python suites including setup diagnostics, the carousel and device-state tests, and BrighterScript validation. It builds the default package in memory with fake settings and compares the contents to the checkout. The state tests simulate PIN lockout, playback checkpoints, resume, watched status and ratings.

Before a release, follow the [release checklist](docs/release-checks.md). TV rendering, actual device storage and live playback require separate verification.

[GitHub Actions](.github/workflows/ci.yml) runs the same checks on Windows for pushes, pull requests and manual runs. It also checks workflow syntax, scans fetched Git history for secrets with redacted output and audits dependencies against public advisory databases. These extra steps require network access. The workflow has read-only repository access and no deployment step.

When you have a private [configuration](docs/configuration.md), run `& ./scripts/doctor.ps1 -CheckConfig` on the development branch. This checks local settings without showing the deployment target. The default diagnostic and guided setup work without a configuration file.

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

## Project information

See the manifest for [Build 0.15.0](manifest), the [change log](CHANGELOG.md), [contribution guide](CONTRIBUTING.md) and [security guidance](SECURITY.md). The [artwork gallery](docs/screenshots/README.md) shows the included channel graphics.

## License

Copyright 2026 Todd Kemmerling. The original code, documentation and 22 tracked graphics are licensed under [Apache 2.0](LICENSE). See [NOTICE](NOTICE) and [third-party notices](THIRD_PARTY_NOTICES.md) for the scope, separately installed tools and TMDB exclusions.
