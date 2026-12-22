# Change log

## v0.16.0 developer preview

### Setup and configuration

- Preview tool installation on Windows before applying changes. Reuse matching Python and JavaScript tools and detect incomplete installations.
- Check configuration locally with `./scripts/doctor.ps1 -CheckConfig`. Deployment previews hide target details by default. Use `-ShowTarget` only for private review.
- Follow the [guided setup](docs/installation.md#guided-setup) or use [manual setup](docs/installation.md#manual-setup) for v0.15.0.
- Expanded the contributor guide and documented dependency warnings and recovery steps.

### Verification and limitations

- Verified guided installation from a clean Windows checkout. The offline checks cover 62 Python tests, carousel and device-state simulations, and BrighterScript validation.
- Physical installation, playback and registry preservation during upgrades remain unverified. Use a dedicated test Roku with an empty developer slot.
- The tests simulate cloud services. This review did not include a live AWS deployment.

## v0.15.0 developer preview

[Build 0.15.0](https://github.com/tkemmerling/signal-and-imagination-roku/blob/v0.15.0/manifest) is the first source preview of Signal and Imagination. Browse a private S3 library, search by filename, resume individual versions and keep favorites on the Roku. Start with [offline setup](docs/installation.md) before provisioning AWS resources, which can incur charges.

### Installation and known limits

- Use a fresh checkout and an empty developer slot on a test Roku. Leave an existing installation in place if its data matters. An upgrade could lose access to the saved PIN, resume positions, watched history and ratings. There is no migration or restore tool.
- The local checks exercise packaging and simulated device behavior. Installation, rendering, playback and registry preservation across upgrades have not been verified on a physical Roku for this build.
- This preview distributes source. Build your own channel locally. A configured ZIP contains a device credential and must remain private.

### Development checks

- Added a default package integrity test, simulated PIN and playback state checks, and a release checklist.
- Added a single offline test command and a Windows workflow for tests, dependency audits and secret scanning.
- Pinned the test dependencies and switched the carousel tests to the RokuCommunity BrightScript interpreter.

### Roku application

- Added the Signal and Imagination channel tiles, splash screens, PIN heading and Settings label.
- Kept device-local PIN, progress, watched and ratings records under their original storage names.
- Updated the installer and playback checks to recognize the branded channel and stop on another developer-slot app.

### Setup and operations

- Moved deployment settings into a private local configuration with AWS account, bucket and region checks.
- Added a local deployment preview, an explicit package file list and offline portability tests.
- Made microphone measurement and TV mute changes opt-in.
- Added [setup guides](docs/installation.md), [architecture notes](docs/architecture.md) and [troubleshooting](docs/troubleshooting.md).

### Licensing and attribution

- Added 18 owner-created interface images alongside the four approved channel graphics.
- Included license and attribution files in the local package and updated the Credits screen.
- Kept the third-party logo, metadata and media outside Git.

### Metadata choices

- Defaulted both the channel and API to filename browsing without a logo or provider credentials.
- Isolated fresh TMDB data in an expiring prefix. Added lifecycle checks, a serving cutoff and read-only legacy inventory.
- Restricted projected artwork to separately approved files with matching checksums.
- Left all existing caches and media untouched. Review [earlier caches](docs/tmdb-setup.md#previous-installations) separately.
