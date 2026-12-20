# Contributor guide

Read [README.md](README.md), the [manifest](manifest) and [carousel format](scripts/carousel.md). Use PowerShell 7 at the root. Keep local configuration, packages, logs, credentials, signed links and personal media out of Git.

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
