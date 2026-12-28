# Configuration

[Installation](installation.md) / Configuration

Keep the checked-in [template](../config.example.json) free of personal values. Create your private copy once, even if you skipped the local JavaScript tools.

```powershell
New-Item -ItemType Directory -Force -Path .local | Out-Null
if (-not (Test-Path -LiteralPath .local/config.json)) {
    Copy-Item -LiteralPath config.example.json -Destination .local/config.json -ErrorAction Stop
}
```

Edit `.local/config.json` in a text editor. Use four target strings and an optional metadata mode. This example is fictional. Replace all four values.

```json
{
  "account": "000000000000",
  "region": "us-east-1",
  "bucket": "example-signal-library",
  "stack": "SignalLibrary",
  "metadata": "off"
}
```

| Field | Expected value |
| --- | --- |
| `account` | The bucket owner's 12-digit AWS account ID. Keep leading zeros. |
| `region` | The bucket region in the standard AWS partition. |
| `bucket` | A dedicated general purpose bucket. The tools accept 3 to 63 lowercase letters, digits and hyphens, beginning and ending with a letter or digit. Omit the S3 URL prefix. |
| `stack` | A new CloudFormation stack name, beginning with a letter, up to 64 letters, digits or hyphens. |

The [validator](../scripts/config_validation.py) checks the shape of each value. Save one UTF-8 JSON object, with or without a byte order mark. Use the exact lowercase field names once each. Keep all values as strings without surrounding whitespace. Unknown fields, duplicate keys and placeholders such as `REPLACE_ME` or the all-zero account are rejected. The example bucket alone produces a warning. The example region and stack are usable when appropriate.

A local preview cannot verify that a bucket exists or that your account owns it. The live tools check the caller, bucket owner and region before proceeding.

## Metadata modes

Choose one value for `metadata`. Existing four-field configurations default to `off`.

| Value | Channel and API behavior |
| --- | --- |
| `off` | Browse by filename with title-only cards. No TMDB logo, token, metadata requests or cached artwork needed. |
| `tmdb` | Use [plain posters and metadata](tmdb-setup.md). Requires a local attribution mark, a separate importer credential and verified storage expiration. |
| `owned` | Use [authorized carousel artwork](../scripts/carousel.md) from a separate operator manifest. No TMDB access or logo. |

A mode change requires an [API update](aws-setup.md#later-updates) and a [new sideload](roku-setup.md#install-the-channel). Preview the target first. Keep the same deployment identity and device token. If the channel and service disagree, metadata is omitted. Switching modes never removes previously stored data.

## Where settings live

| Location | Purpose |
| --- | --- |
| `.local/config.json` | Selected deployment target |
| `.local/device-token.dpapi` | Protected device credential used by the deployer and installer |
| `.local/deployment.json` | Target and regional API endpoint recorded after deployment |
| `.local/tmdb.dpapi` | Optional protected TMDB token. Takes precedence over `TMDB_READ_TOKEN` in the wrapper. |
| `.local/tmdb/` | Private plan, unmatched keys, manual overrides and possible legacy data |
| `.local/owned/` | Independently supplied artwork, rights manifest, render receipts and optional contrast measurements |
| `AWS_PROFILE` | Optional process setting selecting a configured AWS profile |
| `ROKU_INSTALLER_PASSWORD` | Optional process setting for the installer. Prefer the masked prompt for manual use. |

Protect the entire checkout from untrusted writes. Keep backups of the deployment record and protected credential together. A copied protected file may be unusable under another Windows account or on another computer. Keep credentials out of examples, screenshots and shell history.

## Verify the target locally

On v0.16.0 and later, including the v0.19.0 candidate, activate the project Python environment, then run these commands one at a time in PowerShell 7. If either fails, correct the problem before continuing.

```powershell
& ./scripts/doctor.ps1 -CheckConfig
& ./scripts/deploy-api.ps1
```

The first command adds configuration validation to the development checks. The second previews the configuration alone. Neither needs AWS credentials or a Roku. Both hide the account, bucket, stack and configured region. Exit code 1 indicates failure. Correct the [reported fields](troubleshooting.md#configuration-errors) and rerun. The validator leaves the file unchanged.

### Reading the results

With a valid target and `metadata` set to `off`, the local preview prints the following.

```text
[PASS] Configuration validated locally.
[PASS] JSON structure, required fields, account, region, bucket and stack formats.
Target details hidden. Use -ShowTarget with deploy-api.ps1 for private review.
Metadata mode: off
AWS credentials, ownership and availability were not checked. No AWS or Roku connection attempted.
```

A four-field configuration also works. The preview reports that metadata defaults to `off`. A `CFG202` warning permits validation to succeed, but confirm the bucket before deployment.

For example, a numeric account, uppercase region and unsupported metadata mode produce these errors together.

```text
[FAIL] CFG102 Account must be a string containing exactly 12 digits.
[FAIL] CFG104 Region must be a lowercase region such as us-east-1.
[FAIL] CFG109 Metadata must be off, tmdb or owned.
3 configuration errors found.
See docs/configuration.md and docs/troubleshooting.md.
```

Correct each [reported error](troubleshooting.md#configuration-errors) in the private file, save it and rerun the check. Do not paste the file into a public issue.

### Review the target privately

For a private comparison with your intended deployment, run `& ./scripts/deploy-api.ps1 -ShowTarget`. Keep this output out of screenshots and issues. The switch cannot be combined with `-Apply`. Continue to [AWS setup](aws-setup.md) only after reviewing the target.

The original v0.15.0 source archive lacks both new switches. Its plain deployment preview prints target details. Keep that output private too.
