# Contributor guide

Read [README.md](README.md), the [manifest](manifest) and [carousel format](scripts/carousel.md). Use PowerShell 7 at the root. Keep local configuration, packages, logs, credentials, signed links and personal media out of Git.

## Project independence

Keep this checkout self-contained. Use its own source, scripts, documentation, tests and configuration templates. Exchange data through documented formats and APIs. Do not depend on another checkout, its paths, credentials, scripts or artifacts. Keep private development output in ignored local storage.

Support fresh clones and source archives. Keep the operator checkout independent of external worktrees and shared Git object stores. Do not share project inputs through symlinks, junctions or hard links.

## Standing authorization

Within the requested scope, local development, documentation, offline tests with existing tools and diff preparation are permitted. A review or plan authorizes inspection only. Follow any narrower instructions from the operator.

Routine non-force pushes to dedicated feature branches are permitted after destination, diff and privacy review unless the operator requires prior review or prohibits pushing. Obtain explicit approval for each of the following actions.

- Push to main or a release branch, create or push tags, force push or rewrite history.
- Merge pull requests, delete branches, publish or edit releases, or change repository visibility or protections.
- Install software, dependencies or Roku channels. Deploy to AWS or change cloud resources or data.
- Contact a Roku, including queries, screenshots, launches and remote commands. Capture microphone audio or change volume.
- Modify credential or PIN files, saved PIN settings, playback history, ratings or other device data.
- Delete, relocate or replace project directories. Discard, overwrite or otherwise destroy existing work.

## Git and workspace safeguards

The authoritative upstream is `tkemmerling/signal-and-imagination-roku`. Before Git writes, verify the root, branch, effective fetch and push destinations, and staged, unstaged and untracked changes. Preserve unrelated edits. Use a dedicated branch, stage only approved files and review the full proposed commit for private data. Verify author and committer privacy and use the approved GitHub no-reply identity for public commits. Verify CI and dependency audits before merging and the merged commit before branch deletion.

Follow the [workspace safety guide](docs/workspace-safety.md) before publication. Run the applicable portable, repository and operator checks. Report failures, skipped checks and missing tools separately. Do not automatically repair violations.

## Local secrets and configuration

Use ignored project-local settings and synthetic fixtures. Separate user and test credentials. Never display or log PINs, passwords or tokens, reuse another project's credentials or edit credentials as a test side effect. Use placeholders in examples, redact diagnostics and validate configuration before authorized connected work. Keep captures and configured packages private.

## Release compatibility

Preserve exact media keys, registry formats, authenticated API access and private storage. Require an approved migration and recovery plan for registry changes. Maintain configuration and metadata compatibility where possible. Keep release documentation and versions aligned. Publish source-only Developer Previews unless a different distribution is authorized. Distinguish simulations, hardware evidence and independent installation tests. Disclose outstanding limitations in release notes.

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
