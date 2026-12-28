# Change log

## v0.19.0 Developer Preview

[Published December 28, 2026](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.19.0) as a source-only prerelease.

### Artwork and metadata

- Prepare authorized posters, backdrops and synopses. [Preview the proposed artwork index offline](scripts/carousel.md#offline-preparation) before connecting to AWS.
- Check source and output hashes, JPEG dimensions and rendering receipts. Stop publication if the proposed index would lose existing titles, fields or video associations.

### Windows setup

- Verify SHA-256 hashes when installing the 11 approved Python wheels on Windows x64 with CPython 3.12. Guided setup, manual setup and CI share the installer.
- Reject missing or incorrect hashes and non-exact versions before invoking pip. Reusing an environment checks installed versions without rechecking the original downloads.
- Keep the Python pins, npm lockfile and security override unchanged. See [setup recovery](docs/troubleshooting.md#guided-setup-recovery) and [dependency maintenance](CONTRIBUTING.md#updating-dependencies).

### Testing and limitations

- Expand the Python suite to 213 tests and exercise replay history after completion. The Roku application and Lambda source are unchanged from v0.18.0.
- Document [live playback on one development TV](docs/hardware-validation.md) and provide an [independent testing guide](docs/independent-testing.md) and [report template](docs/hardware-test-report.md).
- A private build verified seeking through Roku's External Control Protocol (ECP). Independent confirmation of motion, sound and synchronization for Orbit Long at startup and after both seeks remains open in [#15](https://github.com/tkemmerling/signal-and-imagination-roku/issues/15).
- Fresh installation of the public distribution remains unverified ([#13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13)). Use a dedicated test device with an empty developer slot. Upgrades can leave the PIN, history and ratings inaccessible. Registry backup and migration remain unsupported.

## v0.18.0 developer preview

[Published December 27, 2026](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.18.0) as a source-only prerelease.

### Saved settings and recovery

- Added validation for playback history, watched status and ratings.
- Added verification of registry writes before updating application state.
- Added storage capacity warnings and safeguards against overwriting unreadable records.
- Prevented initial PIN setup when existing viewing records are detected without PIN information.
- Expanded offline registry and recovery coverage to 96 tests.
- Improved rating failure messages for unreadable records and failed verification.
- Prevented misleading retry warnings when storage capacity blocks an update.
- Documented [recovery limits and safe upgrade procedures](docs/registry-recovery.md).

### Validation limits

- Private builds completed [twelve registry validation scenarios](docs/hardware-validation.md#registry-safeguards-and-physical-validation) on one Roku TV, including eight persistence checks and four controlled fault simulations.
- Eight additional simulated scenarios verified capacity warnings and save failures. Fresh installation, live streaming and upgrade safety remain unverified for this published preview.
- Registry backup, import and migration remain unsupported.

## v0.17.0 developer preview

[Published December 26, 2026](https://github.com/tkemmerling/signal-and-imagination-roku/releases/tag/v0.17.0) as a source-only prerelease.

### Playback and browsing

- The player reports position every second instead of every five seconds for more accurate resume prompts. Normal saves remain throttled to 15 seconds. Pause and Back still save eligible progress.
- If a refresh fails, keep browsing the previous library. Automatic refresh waits 60 seconds after failure or cancellation. Press OK on the retry prompt to try again immediately.
- Retry a failed search or playback request without retyping the query or reselecting the movie. Playback retries request a fresh link for the same version and start position. An error after playback starts returns you to browsing.
- The channel rejects malformed catalog pages and playback responses and ignores results from canceled requests.

### Saved settings and diagnostics

- The channel checks saved PIN settings after writing them and stays locked if it cannot verify the record. This build fixes a development-only regression that rejected valid integer counters on Roku.
- [Installer](docs/troubleshooting.md#installation-and-device) and [deployment](docs/troubleshooting.md#deployment-and-access) errors now include recovery guidance. The scripts omit raw console lines and CloudFormation failure reasons. Keep diagnostic output private.
- Added 24 offline diagnostic tests and expanded simulations of link expiration, checkpoint recovery, PIN storage and SceneGraph callbacks.

### Validation and limits

- Offline checks use synthetic services and device state. The [hardware report](docs/hardware-validation.md) covers private builds on one Roku TV with bundled clips. This preview has not been installed on a Roku or tested against a live AWS deployment.
- Use a dedicated test Roku with an empty developer slot. Upgrading may make your PIN, progress and ratings inaccessible. There is no registry backup or restore tool.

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
