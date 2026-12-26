# Roadmap

[Signal and Imagination](README.md) · [Change log](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

The [v0.16.0 setup milestone](CHANGELOG.md#v0160-developer-preview) is complete. Guided setup and local configuration checks are available in the source tree. These milestones describe proposed work. Version targets may change as we learn from testing.

| Target | Goal | How to check it |
| --- | --- | --- |
| [v0.17.0 candidate](CHANGELOG.md#v0170-developer-preview-candidate) | Improve diagnostics, playback recovery and automated tests | Run the offline suite from a clean checkout. Check that synthetic failures give useful guidance without exposing credentials, signed links or private filenames. |
| v0.18.0 | Investigate registry preservation | Document what Roku supports for PIN records, progress and ratings. Test any recovery approach with disposable data. If reliable recovery is unavailable, document that limit and keep fresh installs as the recommendation. |
| v0.19.0 | Validate on independent hardware | Record the model and firmware, then verify a fresh install, PIN gating, navigation, video, sound, resume and ratings on a dedicated test Roku. Assess upgrades separately. |
| v1.0.0 | Make setup and playback reproducible | Have an independent tester follow the published guide from a clean checkout through playback. Publish tested configurations, known limits and the supported upgrade policy. |

## Help test the preview

Start with the [offline checks](README.md#local-checks). For hardware tests, follow the [release checklist](docs/release-checks.md) with disposable media on a dedicated device. Leave any installation with valuable history intact.

Report the build, relevant tools or device model, expected behavior and what happened. Replace real library names with examples. Keep raw logs, credentials and device captures private. Use the [security reporting guide](SECURITY.md) for sensitive findings.
