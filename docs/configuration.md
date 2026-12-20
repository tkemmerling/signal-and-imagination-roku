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

The [validator](../scripts/settings.py) checks the shape of each value. A local preview cannot verify that a bucket exists or that your account owns it. The live tools check the caller, bucket owner and region before proceeding.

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

```powershell
& .\scripts\deploy-api.ps1
```

Compare the printed values to your intended deployment privately. Without `-Apply`, this reads the target and exits before contacting AWS. Continue to [AWS setup](aws-setup.md).
