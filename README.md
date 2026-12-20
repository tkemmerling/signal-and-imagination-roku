# Signal and Imagination

Browse your own private Amazon S3 video library on Roku. Pick a collection, jump to a letter, or search by filename. Open a title to choose a version, rate it, or resume where you left off.

**[Build 0.15.0](manifest) · Developer preview · Windows and PowerShell 7** · [Release notes](CHANGELOG.md)

> **Use a fresh installation on a Roku with an empty developer slot.** Upgrades have not been tested on a physical Roku. You could lose access to your PIN, playback history and ratings. If you rely on an existing channel, leave it installed and start with the [offline checks](#local-checks).

![Launch artwork showing a radio telescope sending a golden signal to a whale filled with mountains and a winding river](images/splash-hd.jpg)

**Filename browsing is the default.** The source includes all 22 project images. Live playback requires your own media, a private S3 bucket and the authenticated API. No TMDB key, logo or metadata service is required. Choose an optional [metadata mode](docs/configuration.md#metadata-modes) before deployment if you want artwork.

## Start here

| Goal | Guide |
| --- | --- |
| Set up a checkout and check the files | [Installation](docs/installation.md) |
| Understand the data flow and API | [Architecture](docs/architecture.md) |
| Choose a deployment target and protect local settings | [Configuration](docs/configuration.md) |
| Set up a private library and deploy the API | [AWS setup](docs/aws-setup.md) |
| Install on a Roku and test playback | [Roku setup](docs/roku-setup.md) |
| Add optional artwork | [TMDB plain images](docs/tmdb-setup.md) or [authorized carousel textures](scripts/carousel.md) |
| Diagnose a failure | [Troubleshooting](docs/troubleshooting.md) |

The Roku asks your API for a catalog and temporary playback links. Video streams directly from private S3. Each installation uses a device credential, and a separate six-digit PIN gates the interface. Progress, watched status and ratings stay on the Roku. [See what runs where](docs/architecture.md#where-data-lives).

## Local checks

After [installing the local tools](docs/installation.md#set-up-the-tools), run these checks with simulated devices and AWS responses. The renderer test uses a bundled project image in a temporary folder. No credentials or TV are needed.

```powershell
& ./scripts/check.ps1
```

This runs syntax checks, three Python suites, the carousel and device-state tests, and BrighterScript validation. It builds the default package in memory with fake settings and compares the contents to the checkout. The state tests simulate PIN lockout, playback checkpoints, resume, watched status and ratings.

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


## Project information

See the [change log](CHANGELOG.md), [contribution guide](CONTRIBUTING.md) and [security guidance](SECURITY.md). The [artwork gallery](docs/screenshots/README.md) shows the included channel graphics.

## License

Copyright 2026 Todd Kemmerling. The original code, documentation and 22 tracked graphics are licensed under [Apache 2.0](LICENSE). See [NOTICE](NOTICE) and [third-party notices](THIRD_PARTY_NOTICES.md) for the scope, separately installed tools and TMDB exclusions.
