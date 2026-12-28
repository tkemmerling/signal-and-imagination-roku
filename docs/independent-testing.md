# Independent Roku installation test

Use this guide to verify a fresh installation of a published Signal and Imagination release for [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13). Copy the [hardware test report](hardware-test-report.md) into a private working file before starting. Record each result as you go.

## Before you start

You need a dedicated Roku, a trusted private network, a [supported Windows environment](installation.md#system-requirements), a clean release checkout and access to an authorized demonstration service with synthetic media. Use a disposable six-digit channel PIN.

**Stop if the slot is occupied, its state is uncertain or the device contains settings you cannot afford to lose.** Leave existing apps, developer keys and registry data in place. Never reset a device to qualify for this test. An empty slot alone does not prove that no saved records exist.

This guide does not authorize a deployment or use of someone else's credentials. If the service or device is unavailable, mark the affected check Blocked and leave later checks Not tested.

## Installation and checksum

- **FI-01** Confirm the owner authorized this dedicated test device.
- **FI-02** Inspect the developer installer before upload.
- **FI-03** Record the Roku model.
- **FI-04** Record the software version.

Follow [Roku setup](roku-setup.md#before-installing) on the authorized test device. In the developer installer, verify that no package is listed. Even an existing package with the same filename disqualifies this run. Record the model, OS version and build without serial numbers or addresses.

- **FI-05** Identify the public source.
- **FI-06** Check source integrity.
- **FI-07** Run the offline checks.
- **FI-08** Check the package inputs.
- **FI-09** Verify the authorized demonstration service.

Follow the [installation guide](installation.md#choose-how-to-obtain-the-source) for the exact public tag under test. Use its documented local configuration only. Exclude modified lab builds. In a fresh Git checkout, run these commands from the project root in PowerShell 7 before configuring the channel.

```powershell
git describe --tags --exact-match
git rev-parse HEAD
git status --short
Get-Content ./manifest
```

Confirm the intended tag, matching manifest version and clean status. Stop on an unexpected result. For a source archive, verify the tag and corresponding commit against the published release. If you cannot verify the source, stop.

With the [release tools](installation.md#set-up-the-tools) ready, run the offline suite.

```powershell
& ./scripts/check.ps1
```

Resolve failures before proceeding. Follow the [package check](installation.md#check-the-package) and [service verification](aws-setup.md#verify-the-service) for the authorized configuration. Keep the credential-bearing package private.

- **FI-10** Upload once to the confirmed empty slot.
- **FI-11** Check the installer response.
- **FI-12** Verify the installed checksum.

Recheck the empty slot immediately before following [Install the channel](roku-setup.md#install-the-channel). The installer checks the upload response and reads back the installed checksum before printing `Roku installation verified.` Record the outcomes separately. An already-installed message means the upload was skipped.

If the upload times out or the checksum differs, stop and check the installed state privately before considering a retry. A verified transfer followed by `ROKU103` means startup is unconfirmed. Record what the TV shows and follow [installer troubleshooting](troubleshooting.md#installation-and-device). Do not repeat the upload to obtain a console message.

## Startup and PIN protection

- **FI-13** Observe startup on the TV.
- **FI-14** Identify the initial prompt.
- **FI-15** Observe the library until confirmation.
- **FI-16** Choose a disposable PIN privately.
- **FI-17** Confirm the same PIN privately.
- **FI-18** Wait for the library.

Stop on an existing PIN prompt during first launch, a storage error, a rejected PIN or catalog exposure before confirmation. Record the observed stage without capturing the keypad. See [saved settings and recovery](registry-recovery.md).

## Navigation and relaunch

- **FI-19** Move the selection.
- **FI-20** Open details, return with Back, then try search and collections.
- **FI-21** Exit the channel normally.
- **FI-22** Relaunch the installed channel.
- **FI-23** Enter the existing PIN privately.
- **FI-24** Navigate after unlock.

Record whether you used Roku External Control Protocol (ECP) or a handheld remote. If setup reappears on relaunch, stop before entering digits. A system restart is optional and requires separate authorization.

## Submit the report

Review the [report](hardware-test-report.md) for private data. Post sanitized results on [issue #13](https://github.com/tkemmerling/signal-and-imagination-roku/issues/13). Include failures and blocked steps. Keep raw logs, screenshots, PINs, passwords, device identifiers, addresses, tokens, signed links, personal media names and configured packages private.

Report optional playback, audio, resume, ratings and restart observations separately. See the [release checklist](release-checks.md#authorized-device-review) for broader coverage.
