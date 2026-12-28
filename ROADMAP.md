# Roadmap

[Signal and Imagination](README.md) · [Change log](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

## Completed milestones

| Preview | Delivered |
| --- | --- |
| [v0.18.0](CHANGELOG.md#v0180-developer-preview) | Verified registry writes, storage warnings and [recovery guidance](docs/registry-recovery.md) |
| [v0.17.0](CHANGELOG.md#v0170-developer-preview) | Diagnostic privacy, playback recovery and expanded automated tests |
| [v0.16.0](CHANGELOG.md#v0160-developer-preview) | Guided Windows setup and local configuration checks |
| [v0.15.0](CHANGELOG.md#v0150-developer-preview) | Initial open-source developer preview |

## v0.19.0 Developer Preview candidate

The [candidate](CHANGELOG.md#v0190-developer-preview-candidate) adds offline previews for owned artwork, hash-verified Python installation and [hardware test evidence](docs/hardware-validation.md) from one development TV. The independent hardware milestone moves to v0.20.0.

## Proposed milestones

The [registry investigation](https://github.com/tkemmerling/signal-and-imagination-roku/issues/16) is complete. [Recovery limits](docs/registry-recovery.md#recovery-limits) still apply. Independent hardware validation is next.

| Target | Goal | How to check it |
| --- | --- | --- |
| v0.20.0 | Validate on independent hardware | Record model and firmware. Verify an [empty-slot installation, PIN and navigation](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13), resume and ratings. Independently confirm [Orbit Long picture, sound and sync](https://github.com/tkemmerling/signal-and-imagination-roku/issues/15) at startup and after seeking in both directions. Assess upgrades separately. |
| v1.0.0 | Make setup and playback reproducible | Have an independent tester follow the published guide from a clean checkout through playback. Publish tested configurations, known limits and the supported upgrade policy. |

## Help test the preview

Start with the [offline checks](README.md#local-checks). For hardware tests, follow the [release checklist](docs/release-checks.md) with disposable media on a dedicated device. Leave any installation with valuable history intact.

Report the build, relevant tools or device model, expected behavior and what happened. Replace real library names with examples. Keep raw logs, credentials and device captures private. Use the [security reporting guide](SECURITY.md) for sensitive findings.
