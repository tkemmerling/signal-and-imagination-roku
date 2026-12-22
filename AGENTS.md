# Contributor guide

Read [README.md](README.md), the [manifest](manifest) and [carousel format](scripts/carousel.md). Use PowerShell 7 at the root. Keep local configuration, packages, logs, credentials, signed links and personal media out of Git.

## Project management and issue tracking

Use [GitHub Issues](https://github.com/tkemmerling/signal-and-imagination-roku/issues) for bugs, feature requests, tests and maintenance. Use the project board for status and milestones for release targets. See [the reporting guide](README.md#issues-and-feature-requests).

### Before starting work

1. Search open and closed issues and pull requests for related work. Reuse the existing issue or draft one for approval.
2. Record the problem, acceptance criteria and verification method. Add a type, component and one priority. Remove `needs-triage` after review. Leave unscheduled work without a milestone.
3. Move accepted work from **Backlog** to **Planned**. When implementation begins, move it to **In Progress** and use a focused branch. Include the issue number when available, for example `fix/123-resume-position`, `feature/124-playback-controls`, `docs/125-installation`, `test/126-registry` or `chore/127-dependencies`.

### Verification and completion

1. Implement the smallest change that meets the acceptance criteria. Move it to **Testing** and run the relevant checks. Report simulations, physical observations and skipped checks separately.
2. Review the complete diff for scope and private data. Present it before pushing when requested. Open a linked pull request and move the issue to **In Review**.
3. Use `Closes #123` only if merging satisfies every acceptance criterion. Otherwise use `Refs #123` and identify outstanding checks. Keep hardware-dependent issues open with `needs-hardware` until verified.
4. Check CI, obtain required approval, merge and verify the result on the default branch. Remove the completed branch when authorized. Return unfinished issues to **Testing** or **In Progress**. Mark verified work **Done** and record user-facing changes in the release notes.

### Privacy and authorization

Use synthetic examples. Keep credentials, device identifiers, private addresses, media names, signed URLs, raw logs and configured packages out of public reports. Follow [SECURITY.md](SECURITY.md) for sensitive findings.

An issue, label or board status does not authorize a push, merge, deployment, installation, publication or destructive operation. Follow the operator's approval instructions.

## Source map

- `source/main.brs` creates the screen. `components/PrivateChannelScene.*` handles focus, dialogs and playback.
- `Home.brs` and `MovieCard.*` control the carousel. Keep nine cards, eleven poses and panel 7 of 15 aligned with the renderer.
- `PrivateChannelPin.*`, `MovieProgress.brs` and `VideoRatings.brs` store device state. Never clear it for tests. Keep catalog access behind unlock and preserve progress by exact video key. Only finished playback marks a title watched.
- `MovieApiTask.*` handles requests off the render thread. Keep authorization separate from the PIN.
- `api/movies.py` and `api/stack.yml` define the service. Preserve key validation, the reserved metadata prefix and read-only media permissions.
- `scripts/package-files.txt` is the explicit package allowlist. Review additions individually.

## Validation

Run the README local checks before release. Update the test extraction boundaries if moving carousel routines. Keep manifest and README versions aligned. Test small shelves, reversals, scrolling, focus, resume and alternate versions on an authorized device before shipping. Treat simulated checks and real playback as separate evidence.

Never run live deployments, publishing, sideloading, microphone checks or remote-control actions as part of an offline test. Review target settings and preview paths before authorized live work. Never publish a generated Roku ZIP.
