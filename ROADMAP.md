# Roadmap

[Signal and Imagination](README.md) · [Change log](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

## Completed milestones

| Preview | Delivered |
| --- | --- |
| [v0.17.0](CHANGELOG.md#v0170-developer-preview) | Diagnostic privacy, playback recovery and expanded automated tests |
| [v0.16.0](CHANGELOG.md#v0160-developer-preview) | Guided Windows setup and local configuration checks |
| [v0.15.0](CHANGELOG.md#v0150-developer-preview) | Initial open-source developer preview |

## Proposed milestones

Registry preservation is the next investigation. Version targets may change as we learn from testing.

| Target | Goal | How to check it |
| --- | --- | --- |
| v0.18.0 | Investigate registry preservation | Document what Roku supports for PIN records, progress and ratings. Test any recovery approach with disposable data. If reliable recovery is unavailable, document that limit and keep fresh installs as the recommendation. |
| v0.19.0 | Validate on independent hardware | Record the model and firmware, then verify a fresh install, PIN gating, navigation, video, sound, resume and ratings on a dedicated test Roku. Assess upgrades separately. |
| v1.0.0 | Make setup and playback reproducible | Have an independent tester follow the published guide from a clean checkout through playback. Publish tested configurations, known limits and the supported upgrade policy. |

## Help test the preview

Start with the [offline checks](README.md#local-checks). For hardware tests, follow the [release checklist](docs/release-checks.md) with disposable media on a dedicated device. Leave any installation with valuable history intact.

Report the build, relevant tools or device model, expected behavior and what happened. Replace real library names with examples. Keep raw logs, credentials and device captures private. Use the [security reporting guide](SECURITY.md) for sensitive findings.
