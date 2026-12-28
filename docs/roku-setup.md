# Roku setup

[Installation](installation.md) / Roku setup

## Before installing

Use this developer preview for a fresh install on a test Roku with an empty developer slot. If the slot is occupied, leave that installation in place. Do not uninstall it or change developer keys to try this preview.

Roku stores [registry data by developer ID](https://developer.roku.com/dev/docs/roregistry). The installer checks the archive name and verifies an upload checksum. Neither check guarantees that the updated app can still access your saved PIN, playback history or ratings. Upgrades of the public package remain unverified.

In [one private upgrade test](hardware-validation.md#upgrade-history), the upload passed its checksum check but the channel could not read a saved PIN record. This project provides no registry backup or restore tool. Reinstalling an earlier package cannot guarantee recovery of your data.

If a previously configured device unexpectedly asks you to choose a PIN, stop without entering digits. A setup prompt alone cannot tell you whether prior records were erased or are inaccessible.

Complete the [package check](installation.md#check-the-package) and [service verification](aws-setup.md#verify-the-service) first. The app is sideloaded from your PC. The installer sends a credential-bearing package over local HTTP. Use a trusted private network.

### Protect existing viewing settings

A matching upload checksum verifies the package transfer. Check compatibility and access to saved settings separately. The v0.19.0 candidate retains the v0.18.0 safeguards against unreadable records and unsuccessful saves. The channel cannot recover erased data or guarantee preservation across installations.

Read [Saved settings and recovery](registry-recovery.md) before considering an upgrade.

## Enable developer mode

Follow [Roku's developer setup guide](https://developer.roku.com/dev/docs/developer-setup) for enrollment and device instructions. On the remote, press **Home** three times, **Up** twice, then **Right, Left, Right, Left, Right**. Record the private address, enable the development installer, review the agreement and set the developer password. Allow the device to restart.

The developer installer uses `rokudev`. The developer password, channel PIN and API credential serve different purposes. See [security guidance](../SECURITY.md).

## Install the channel

```powershell
$roku = Read-Host 'Private Roku IPv4 address'
& .\scripts\sideload.ps1 -Target $roku
```

Enter the IP address alone. Only owned mode measures local backdrops. The installer checks the package list and API before it asks for the developer password. It accepts an empty developer slot or an installed `signal-and-imagination.zip`. It stops for another package, including the original private build.

A changed upload is checked against the installed checksum. An identical package skips the upload. The startup console can report a PIN prompt, catalog load or home screen. A timeout after upload needs an [installed-state check](troubleshooting.md#installation-and-device) before any retry.

## First viewing

1. Open **Signal and Imagination**. On a fresh installation, choose and confirm a six-digit PIN on the TV. On later launches, enter the existing PIN.
2. Wait for a focused poster. Use **Up** twice to reach collections outside search. Choose one with **Left** or **Right** and press **OK**.
3. Open details with **OK**. Choose the intended version, then play it. Check moving picture and sound on the TV.
4. After at least five seconds, pause, press **Back**, then reopen the same version to check resume. Playing to completion changes watched history.

See the full [remote controls](../README.md#remote-controls).

## Optional playback checks

The physical remote works independently of these network tests. For automated checks, review [Roku network control](https://developer.roku.com/dev/docs/external-control-api) and set **Settings > System > Advanced system settings > Control by mobile apps > Network access** to **Enabled** on a trusted network. Keep this channel active. Use the same PowerShell session with `$roku` defined.

With a video playing, run the default progress check.

```powershell
python scripts/verify-playback.py $roku --start playing
```

It checks three advances and leaves playback running. Audio access is skipped. Use `--start poster` only on a focused poster, or `--start resume` only with Resume highlighted. These modes send a key immediately after preflight and attempt to leave active playback afterward. Inspect any dialog before proceeding.

### Optional sound measurement

**This mode samples the PC microphone and toggles global TV mute.** Confirm built-in speakers, comfortable volume and about a minute of steady audio. Use FFmpeg with DirectShow and a permitted microphone. List inputs with `ffmpeg -hide_banner -list_devices true -f dshow -i dummy`. The placeholder can cause an error after listing devices.

```powershell
$mic = Read-Host 'Exact DirectShow microphone name'
python scripts/verify-playback.py $roku --start playing --audio --mic $mic
```

The script measures levels without saving audio and attempts to restore mute. Exit 0 requires playback advancement and, in audio mode, two gains of at least 6 dB by default. Exit 1 means failure or interruption. For exit 2, distinguish argument errors from inconclusive audio using the message. Check mute on the TV after an interruption. Only a viewer can confirm the intended picture, soundtrack and synchronization.
