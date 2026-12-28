# Saved settings and recovery

Reinstalling Signal and Imagination restores application files. It cannot guarantee recovery of the PIN, history or ratings stored on your Roku. If you rely on an existing installation, leave it in place. Use a dedicated test Roku with an empty developer slot.

**Unexpected PIN setup after an update?** Stop without entering digits. Exit the channel and leave the application and developer keys unchanged. A setup prompt alone cannot tell you whether the records were erased or the app lost access to them.

## What the channel saves

| Information | Roku registry section and key | Purpose |
| --- | --- | --- |
| Salted PIN verification record, failed attempts and lockout deadline | `PrivateChannelPin` / `state` | Local access control |
| Resume positions | `PrivateChannelPlayback` / `recent` | Continue Watching |
| Watched history | `PrivateChannelPlayback` / `watched` | Completed playback |
| Positive and negative ratings | `PrivateChannelRatings` / `votes` | Ratings and Favorites |

The channel rebuilds Favorites from positive votes and available catalog entries. Each version has its own [file identity](architecture.md#file-identity-and-history). A renamed file or an unavailable version can appear to have lost its history even when the original record still exists.

A video can display both **Watched** and **Resume**. Watched records a previous completion. Resume records your position during a later viewing. The carousel gives active progress priority over the Watched badge. Completing the video again removes its resume position and preserves its watched status.

## Before an upgrade

1. Confirm that your existing PIN opens the channel. Stop on an unexpected prompt or rejection.
2. Check representative resume positions, watched titles and ratings for the exact versions you use. Keep your observations private.
3. Preserve the development environment, developer identity, previous source and private configuration securely. These files do not contain a backup of your viewing records.
4. Review the [installation precautions](roku-setup.md#before-installing) and [hardware validation limits](hardware-validation.md#limits-and-follow-up) before deciding whether to proceed.

## When saved settings cannot be read

v0.18.0 is the first published preview to include these safeguards. Earlier previews lack these checks.

After unlock, the app checks resume positions, watched history and ratings independently. If anything looks missing, check the title and version before playing or voting again. If the discrepancy persists, stop and [report the symptom](#reporting-a-problem-safely).

| Record condition | Expected behavior |
| --- | --- |
| Valid | Load the saved values. |
| Missing | Start with an empty list for that record. A later save can create it. |
| Corrupt | Leave the stored record intact and pause updates to it. |
| Unsupported format | Preserve the record and pause updates to it. |
| Storage unavailable | Block operations that require the unavailable section. |
| Save cannot be verified | Keep the last verified values in memory and suspend affected updates. |

Completion requires both resume and watched records. A failed registry flush suspends all further history and rating writes for the session. The app never prunes older entries to free space. See [saved settings diagnostics](troubleshooting.md#saved-settings-diagnostics) for the next step.

If the PIN record is missing, the channel checks for existing history and ratings before allowing setup. Even an empty saved list blocks setup. If storage is unavailable or the PIN record is unreadable, the channel stays locked. Do not choose a replacement PIN on a previously configured device.

### Rating messages

If a rating fails, the badge and Favorites keep the last verified choice. A banner may appear only once per session. The detail message describes the current attempt.

- If ratings are unreadable or use an unsupported format, leave the saved records intact. Report the code and the channel version.
- If the channel asks you to reopen it, exit and reopen once. Check the rating before voting again. Reopening does not guarantee recovery.
- A low-storage warning alone does not mean the vote failed. If the detail message says there is insufficient space, the change would have increased storage use. Smaller changes may still succeed.
- If the problem persists, follow the reporting guidance below. Do not clear saved settings.

## Recovery limits

[Roku separates registry data by developer ID](https://developer.roku.com/dev/docs/roregistry). An earlier build might regain access to a record if a compatibility problem prevented it from being read. Reinstalling cannot recreate deleted records. Uninstalling or performing a factory reset can erase data.

The project provides no supported way to export or import registry records, recover a forgotten PIN, restore deleted history or transfer settings between devices or developer identities. Do not reset the registry or change developer keys as a troubleshooting step.

## Reporting a problem safely

Include the Roku model, OS version, previous and current app versions, visible diagnostic code and whether the symptom followed an upgrade or restart. Describe what was available before the problem and what changed.

Keep PINs, registry contents, personal titles, device identifiers, credentials, developer keys, signed URLs, private configuration and configured packages out of reports. Follow the [security guidance](../SECURITY.md) for sensitive findings.
