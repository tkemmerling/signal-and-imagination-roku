# Signal and Imagination hardware test report

Copy this template for one [independent installation test](independent-testing.md). Use Pass, Fail, Blocked or Not tested. Record what you observed in each row. If you stop, explain why and leave unattempted checks marked Not tested.

## Test environment

- Test date and time zone
- Roku model, OS version and OS build
- Release tag, Git revision and application manifest version
- Control method (Roku ECP or handheld)
- Synthetic content source (describe the mode only)

## Installation, startup and navigation

Report installation and checksum (FI-01 through FI-12), first startup and PIN protection (FI-13 through FI-18), and navigation and relaunch (FI-19 through FI-24) separately.

| ID | Expected result | Result | Observation |
| --- | --- | --- | --- |
| FI-01 | Authorized device and permission to install. | Not tested | |
| FI-02 | Empty slot confirmed. Stop if occupied or uncertain. | Not tested | |
| FI-03 | Model only, without device identifiers. | Not tested | |
| FI-04 | Roku OS version and build. | Not tested | |
| FI-05 | Exact release tag, commit and manifest version. | Not tested | |
| FI-06 | No source edits or extra package inputs. | Not tested | |
| FI-07 | Suite passes with the expected release tools. | Not tested | |
| FI-08 | All required files present for the selected mode. | Not tested | |
| FI-09 | Synthetic catalog and playable test media available. | Not tested | |
| FI-10 | Fresh transfer, no skip or replacement. | Not tested | |
| FI-11 | Installer reported success. | Not tested | |
| FI-12 | Installed package matches the uploaded bytes. | Not tested | |
| FI-13 | Channel opens without a startup error. | Not tested | |
| FI-14 | New PIN setup appears. | Not tested | |
| FI-15 | Catalog remains hidden throughout setup. | Not tested | |
| FI-16 | Channel advances to confirmation. | Not tested | |
| FI-17 | Confirmation succeeds. | Not tested | |
| FI-18 | Expected synthetic titles and a focused item appear. | Not tested | |
| FI-19 | Focus and title agree. Artwork or fallback matches. | Not tested | |
| FI-20 | Focus returns correctly. Search and browsing work. | Not tested | |
| FI-21 | Roku Home appears. | Not tested | |
| FI-22 | Existing PIN prompt appears with the catalog hidden. | Not tested | |
| FI-23 | Unlock succeeds without another setup. | Not tested | |
| FI-24 | Library loads and selection responds again. | Not tested | |

## Additional observations

Optional checks are separate from the fresh-install results. Leave each one marked Not tested unless observed.

- **Playback and moving picture** (Not tested)
- **Audible sound and synchronization** (Not tested)
- **Resume** (Not tested)
- **Ratings** (Not tested)
- **System restart** (Not tested)

## Outstanding problems

For each problem, include the check ID, reproduction steps, expected behavior, observed behavior and sanitized diagnostic code if available.

## Privacy check before posting

- [ ] Removed PINs, passwords, credentials and signed URLs.
- [ ] Removed private addresses, device identifiers and personal media information.
- [ ] Omitted raw logs, screenshots and configured channel packages.

Post the sanitized report as a comment on [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13).
