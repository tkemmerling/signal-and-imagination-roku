# Roku hardware validation

[Project overview](../README.md) / [Roku setup](roku-setup.md) / Hardware validation

**The published v0.19.0 Developer Preview has not been independently verified on physical Roku hardware.**

Private builds demonstrated live streaming, artwork rendering, playback recovery, ratings and saved-state persistence on one Roku TV. Lab E streamed synthetic media through a private API using modified v0.18.0 source. Earlier builds used bundled clips. The unmodified v0.18.0, v0.17.0 and v0.16.0 previews also remain unverified on hardware.

Fresh installation of the public distribution remains open in [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13). Roku External Control Protocol (ECP) telemetry confirmed position changes. Independent confirmation of Orbit Long motion, sound and synchronization at startup and after both seek directions remains open in [issue #15](https://github.com/tkemmerling/signal-and-imagination-roku/issues/15). These tests do not establish upgrade safety.

Use a dedicated test Roku with an empty developer slot. Leave an existing installation in place if you rely on its data.

## Independent fresh installation

[Issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13) remains open. The Lab E installation replaced an existing package. Its checksum and startup results cannot establish a fresh installation of the public release.

Use the [independent testing guide](independent-testing.md) and [report template](hardware-test-report.md) to document an empty slot, the exact release, the transfer and checksum, first-time PIN setup, and navigation after relaunch.

## Live streaming on Lab E

On December 27 and 28, 2026 (UTC), we tested Lab E (0.18.154) on one Roku TV (C134X, Roku OS 16.0.4 build 853). This private build used v0.18.0 source at `40ba751` with a modified manifest and separate registry sections. It replaced Lab D.3 in the developer slot. The installed checksum matched. The operator confirmed the setup prompt on the TV after the installer could not verify it from the console. This run did not test an empty slot or migration of earlier data.

| Check | Observation |
| --- | --- |
| Access and browsing | The library stayed hidden until PIN confirmation. We saw 14 titles representing 15 files, 13 posters, one backdrop and a title-only fallback. Search, version selection, scrolling and return focus worked. |
| Resume and ratings | The two versions retained separate resume offers at 0:22 and 0:45. Only the liked version appeared in Favorites. The PIN, offers, ratings and Favorites survived an app relaunch and a system restart. |
| First completion | An unwatched control clip resumed at 0:12 and finished without further input. Watched and Play appeared. Only its resume entry disappeared from the visible history. Both version offers and ratings stayed intact. |
| Replay | The short clip showed Watched after reaching the end. Replaying it restored Resume at 0:22 alongside Watched. The long clip retained its negative rating and ended testing with Resume at 0:45. |
| Viewer observations | The viewer confirmed motion and aligned flashes and tones on the short clip, including its final cue on resume. For the long clip the viewer reported flashes and tones every five seconds. Distinct motion and alignment on that clip still need explicit confirmation. |
| Controls | Handheld navigation and playback starts worked. The handheld trial did not establish both seek directions. Network remote commands advanced the long clip from 15.15 to 36.07 seconds and moved it back from 40.23 to 18.06 seconds. Playback continued, paused at 45.79 seconds and returned to browsing with Back. |

Player samples establish position changes. Picture and sound after each seek still need viewer confirmation. We did not measure pitch or audiovisual timing. See [issue #15](https://github.com/tkemmerling/signal-and-imagination-roku/issues/15) for remaining physical checks.

### API-controlled playback verification

On December 28, 2026 (UTC), a follow-up test used Roku's External Control Protocol (ECP) for all remote inputs on the same development TV. The private Lab E build streamed the 90-second version of the synthetic video.

| Check | Observation |
| --- | --- |
| Forward seek | Playback advanced from 15.232 to 36.019 seconds. |
| Backward seek | Playback moved from 46.690 to 27.023 seconds. |
| Pause and return | Playback paused at 36.022 seconds. Back returned to Continue Watching. |
| Resume | The channel offered 0:35. The first resumed player sample was 35.579 seconds. |
| Restoration | The short and long versions again offered 0:22 and 0:45 respectively. Both ratings, Favorites and the completed control title remained unchanged. |

Network-controlled seeking, pause, Back and resume passed. Five pairs of before-and-after screenshots matched exactly across the two versions, Favorites, the control title and Continue Watching.

Player positions advanced after both seeks. This run did not independently verify visible motion, audible sound or synchronization. Handheld seeking remains unverified.

## Test scope

On December 22 and 23, 2026, we tested private Lab C builds on one Roku TV (C134X, Roku OS 16.0.4 build 853). The channel used a separate registry namespace, a synthetic catalog and bundled clips. We sent remote commands over the local network and checked screens, player positions and selected console messages. A viewer assessed picture and sound on the TV.

A pass applies only to the build and conditions listed. Failed means we observed an incorrect result. Blocked means a prerequisite prevented the check. Untested means we did not run that scenario.

## Results

The following results are for Lab C.3 (0.16.149) on December 23 unless otherwise stated.

| Check | Result | Observation |
| --- | --- | --- |
| In-place installation | Passed | The installer accepted the update from Lab C.1 and the installed checksum matched. |
| Unlock and startup | Passed | The existing test PIN opened the library after app relaunch and again after a normal TV restart. |
| Navigation | Passed | All 12 titles in the test collection appeared, including a text-only card. The carousel wrapped and Back restored All after an empty letter filter. |
| Search | Passed | Orbit appeared as one title with two versions. Back from a search with no matches restored browsing. |
| Error recovery | Passed | Injected playback, search and catalog errors allowed retry or return to browsing. An invalid page left the prior shelf visible. |
| Video playback | Passed | Resume continued each version near its saved position. Start over began each within 0.1 seconds of zero. Player positions advanced and the viewer saw moving video. |
| Audio | Passed | The viewer heard a tone on both versions with no obvious sync issue. We did not measure audio levels or sync. |
| Resume | Passed | All six pause and Back trials were within two seconds of the paused position. The largest difference was 1.336 seconds. |
| Completion | Passed | An already watched clip finished naturally and offered Play. It remained watched. Only Orbit appeared in Continue Watching. |
| Ratings and progress after upgrade | Passed | Short retained a positive vote and 0:18, Long a negative vote and 0:41. Only Short appeared in Favorites. These values survived relaunch and a normal TV restart. |
| Fresh installation and initial PIN setup with public source | Untested | The developer slot was already occupied. See [#13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13). |
| Live streaming, handheld playback controls and manual seeking | Untested | Bundled clips and network controls covered a narrower path. See [#15](https://github.com/tkemmerling/signal-and-imagination-roku/issues/15). |

After dismissing a simulated refresh failure, navigation at about 55 seconds produced no new refresh completion marker. Navigation at about 62 seconds produced one. OK also retried immediately in a separate trial. These observations bracket the automatic retry interval. The exact threshold, natural 50-minute expiry and real service outages remain unverified.

## Upgrade history

| Date in 2026 | Build | Check | Result |
| --- | --- | --- | --- |
| Dec 22 | Lab C (0.16.146) | Read saved PIN on relaunch | Failed. The channel rejected an existing record despite a matching package checksum. |
| Dec 22 | Lab C (0.16.146) | Browse after relaunch | Blocked. The channel stayed locked and the catalog remained hidden. |
| Dec 23 | Lab C.1 (0.16.147) | Reproduce the validation failure | Passed. A diagnostic control reproduced the difference between an integer and a boxed integer counter. |
| Dec 23 | Lab C.3 (0.16.149) | Read the existing record after updating C.1 | Passed. The corrected validator accepted the saved record. |

The original Lab B to C installation record is incomplete. We could not reconstruct the two immediate preflight checks or confirm the number of upload acknowledgements. Later tests cannot fill those gaps. Lab C.2 was never installed.

The counter validation regression arose during development after v0.16.0. [PR #26](https://github.com/tkemmerling/signal-and-imagination-roku/pull/26) addressed [#25](https://github.com/tkemmerling/signal-and-imagination-roku/issues/25). The private build exercised the correction before merge. We did not install the merged source separately.

## Limits and follow-up

- Preserved screen values do not demonstrate recovery from erased, damaged or inaccessible registry data. See [registry risks](roku-setup.md#before-installing) and [#16](https://github.com/tkemmerling/signal-and-imagination-roku/issues/16).
- First completion of a previously unwatched file, other Roku models and other firmware versions remain untested in this run.
- For additional device reports, follow the [authorized device checklist](release-checks.md#authorized-device-review) and the reporting criteria in [#18](https://github.com/tkemmerling/signal-and-imagination-roku/issues/18).

## Registry safeguards and physical validation

Private builds on the same Roku TV (C134X, Roku OS 16.0.4 build 853) passed all twelve checks. Lab D (0.17.150) used an isolated registry namespace for the first eight. Lab D.1 (0.17.151) simulated the last four faults. Lab D.2 (0.17.152) and Lab D.3 (0.17.153) tested follow-up fixes with simulated storage. These private build numbers identify test packages only.

Use a dedicated test Roku, an isolated registry namespace, disposable settings and synthetic media. Record the starting values privately. Use controlled fault injection for damaged records, missing PIN information, capacity limits and failed saves. Never fill the real registry or damage existing user records to reproduce a failure.

| ID | Expected observation |
| --- | --- |
| HW-REG-01 | The existing test PIN opens the library after an upgrade. |
| HW-REG-02 | Each test version offers its previous resume position. |
| HW-REG-03 | Previously completed titles retain their watched status. |
| HW-REG-04 | Positive and negative ratings remain on the correct versions. |
| HW-REG-05 | Favorites retains its membership and newest-first order. |
| HW-REG-06 | Updating one version leaves its sibling's rating and progress unchanged. |
| HW-REG-07 | Closing and reopening the channel preserves the test PIN and saved values. |
| HW-REG-08 | A normal system restart preserves the same values. |
| HW-REG-09 | A simulated corrupt record blocks affected writes while independent records remain usable. |
| HW-REG-10 | A simulated missing PIN with existing history blocks setup and displays REG112. |
| HW-REG-11 | Simulated capacity warnings appear after playback without duplicate notices. |
| HW-REG-12 | A simulated verification failure leaves the last verified values visible and blocks affected writes. |

### Persistence on Lab D

Lab D used synthetic media and an isolated registry on the test TV. Six screens matched the pre-upgrade reference after each of three events. All 18 comparisons passed with at most four differing pixels per screen, below the 200-pixel threshold. These checks demonstrate that the app retained access to existing records. They do not demonstrate recovery of deleted records.

| Check | Observation |
| --- | --- |
| HW-REG-01 | The existing disposable PIN unlocked Lab D after the upgrade from Lab C.3. |
| HW-REG-02 | Orbit Long offered 0:41 and Orbit Short offered 0:18. |
| HW-REG-03 | Control and Beacon kept their watched indicators. |
| HW-REG-04 | Long kept its Dislike and Short kept its Like. |
| HW-REG-05 | Liking Solstice placed it ahead of Orbit in Favorites. Removing the Like restored the original selection. |
| HW-REG-06 | Clearing Long's Dislike left Short's rating and resume position unchanged. Restoring the Dislike reproduced Long's original details. |
| HW-REG-07 | After closing and reopening the app, the same PIN worked and all six views matched the baseline. |
| HW-REG-08 | After a system restart confirmed by the TV's uptime, the same PIN worked and all six views still matched. |

### Private fault simulations on one Roku TV

A private development build ran four scenarios with synthetic in-memory history and ratings. Each launch recreated the test data. These observations cover the screen and player behavior of that build only. They do not establish real registry recovery, persistence across restarts or behavior of a published release.

| Check | Observation |
| --- | --- |
| HW-REG-09 | REG104 appeared. A vote failed while an independent resume position changed from 0:41 to 0:07. |
| HW-REG-10 | REG112 hid the library and blocked setup when the simulation supplied history without PIN information. No digits were entered on that screen. |
| HW-REG-11 | At 4,096 simulated bytes free, REG110 appeared after playback closed. The next save advanced the position from 0:07 to 0:11 with no repeat warning observed over 14 seconds. |
| HW-REG-12 | REG109 appeared after a stale read-back. The previous Dislike remained visible through two failed Like attempts. |

### Rating message follow-up on Lab D.2

On the same TV, a private build with simulated storage repeated HW-REG-09 and HW-REG-12. The rating detail message agreed with REG104 and REG109 on the first attempt and after banner expiry. No duplicate banner appeared. Progress still saved with unreadable ratings. After a stale read-back the previous Dislike, resume point and Favorites membership remained intact.

A 1.8-second OK hold left Like selected with focus retained. At zero simulated bytes free, a new Like failed and removing an existing Like succeeded. Navigation cleared the old error before the successful removal. Exact write counts, clearing an error on success alone and preserving unrelated notices were verified offline.

### Capacity and save failures on Lab D.3

Lab D.2 displayed REG111 followed by REG108 even though the capacity check blocked the Like before a write. Lab D.3 passed all eight follow-up scenarios on the same TV. Each launch started with fresh synthetic records in memory. The tests did not fill or damage the device registry.

| Simulated condition | Observation |
| --- | --- |
| New Like with zero bytes free | REG111 appeared with an insufficient storage message and no REG108. Repeating the attempt produced no duplicate banner. |
| New Like with 1,024 bytes free | REG110 appeared without REG108. The rating stayed unchanged. |
| Solstice finished with zero bytes free | After playback closed, REG111 preceded REG106. The details reported an unsaved watched status. No REG107, watched badge or resume point appeared. |
| Back during Solstice with 1,024 bytes free | After playback closed, REG110 preceded REG106. No new resume point appeared. |
| Rejected rating write | REG108 appeared and the Like stayed unset. |
| Rejected completion write | REG107 appeared. Solstice retained its 0:51 checkpoint without a watched badge. |
| Stale rating read-back | REG109 advised reopening the app. Orbit Long retained its Dislike and 0:41 resume position. |
| Removing a Like with zero bytes free | REG111 appeared, but removal succeeded. Reopening Orbit Short's details showed no Like and the original 0:18 resume position. |

Offline tests also confirmed that a capacity warning does not suppress a later write failure in the same session.

Record physical observations separately from injected failures. Follow the [reporting guidance](registry-recovery.md#reporting-a-problem-safely) and keep synthetic test results separate from evidence of real device recovery.
