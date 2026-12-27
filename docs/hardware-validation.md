# Roku hardware validation

[Project overview](../README.md) / [Roku setup](roku-setup.md) / Hardware validation

**The published v0.17.0 and v0.16.0 Developer Previews remain unverified on physical hardware.** The private builds below used bundled media and separate test storage. Their results do not establish fresh installation, live streaming or upgrade safety for either public release.

Use a dedicated test Roku with an empty developer slot. Leave an existing installation in place if you rely on its data.

## Test scope

On December 22 and 23, 2026, we tested private development builds on one Roku TV (C134X, Roku OS 16.0.4 build 853). The channel used a separate registry namespace, a synthetic catalog and bundled clips. We sent remote commands over the local network and checked screens, player positions and selected console messages. A viewer assessed picture and sound on the TV.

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

## Registry safeguards awaiting physical validation

The development safeguards added after v0.17.0 passed offline simulations. The checklist below distinguishes persistence checks from simulated faults. The earlier private tests above predate these safeguards.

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

**Capacity follow-up pending.** Lab D.2 displayed REG111 followed by REG108 for the blocked Like. On a corrected build, verify that blocked ratings and growing watched updates show their capacity warning without REG108 or REG107. Check that blocked progress still produces REG106 after playback and that injected write failures still produce their respective warnings.

Record physical observations separately from injected failures. Follow the [reporting guidance](registry-recovery.md#reporting-a-problem-safely) and keep synthetic test results separate from evidence of real device recovery.
