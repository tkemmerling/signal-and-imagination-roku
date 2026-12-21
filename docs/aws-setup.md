# AWS setup

[Installation](installation.md) / AWS setup

**Before creating resources**, complete the [package check](installation.md#check-the-package) and review [configuration](configuration.md). The stack assumes an existing bucket. It neither creates a media bucket nor uploads your videos.

## Prepare a private library

1. Create or select a [general purpose S3 bucket](https://docs.aws.amazon.com/AmazonS3/latest/userguide/create-bucket-overview.html) in the intended account and region. Keep all Block Public Access settings enabled. Use a dedicated bucket because the service can list and read its contents.
2. Upload at least one nonempty video you have permission to stream. Use MP4, M4V or MKV with codecs supported by your Roku. Start with a known playable short clip.
3. Use top-level folders as collections. Reserve `_tmdb/` for the cache. For automatic matching, put the title and year in the filename or its immediate parent folder.

```text
Movies/
  Example (2024)/
    Example (2024) - 1080p.mp4
    Example (2024) - alternate.mkv
Concerts/
  Example Live (2023).m4v
```

## Choose the operator identity

Use the [Boto3 credential chain](https://boto3.amazonaws.com/v1/documentation/api/latest/guide/credentials.html). If using a named profile, authenticate it using your usual AWS workflow and select it in this shell.

```powershell
$env:AWS_PROFILE = Read-Host 'Configured AWS profile name'
& .\scripts\deploy-api.ps1
```

On the development branch, the local preview hides the target. After it passes, run `& ./scripts/deploy-api.ps1 -ShowTarget` privately to verify the account, region, bucket, stack and metadata mode. The v0.15.0 archive displays the target in the default preview. Never share either detailed output. Review permissions separately for each job.

| Job | Scope |
| --- | --- |
| Preflight and library reads | Verify caller identity, bucket owner and region, list objects and read required media and metadata |
| Stack deployment | Create or update and inspect CloudFormation stacks and events. Provision the API Gateway HTTP API, Lambda, log group and IAM execution role, including passing that role to Lambda. |
| Lambda runtime | The [template](../api/stack.yml) grants bucket listing, object reads and log writes. It grants no S3 writes. |
| Optional artwork publishing | Scope writes to the selected prefix. [TMDB setup](tmdb-setup.md) also requires read access to bucket versioning and lifecycle settings. |

Review [the deployment script](../scripts/deploy-api.py) with the template. It embeds the Python handler and acknowledges IAM resource creation. The stack configures 14-day log retention and an API throttle of two requests per second with a burst of five. Storage, API calls, Lambda, logs and data transfer can incur charges. Estimate video transfer for your expected viewing before deploying.

## First deployment

**Live AWS changes.** Run this only for a new installation after reviewing the target.

```powershell
& .\scripts\deploy-api.ps1 -Apply -InitializeToken
```

The wrapper generates a protected credential if missing. The stack receives its digest. Success writes `.local/deployment.json`. Protect both local files as described in [configuration](configuration.md). If deployment stops, inspect the stack before retrying.

## Verify the service

```powershell
& .\scripts\sideload.ps1 -Target '--check-api'
```

This contacts AWS without installing anything on the TV. It checks anonymous rejection, invalid-key rejection, the first catalog page, a second page if offered and HTTP 206 for a signed range from the first video. It cannot confirm the entire library, playback or audio.

Continue to [Roku setup](roku-setup.md), [TMDB imports](tmdb-setup.md) or [owned artwork](../scripts/carousel.md), according to the deployed mode.

## Later updates

Review the detailed target privately again, then use `& .\scripts\deploy-api.ps1 -Apply` for a live update. The deployer expects the existing project tag, saved target and matching API endpoint. Keep the original token. Never initialize a replacement as a shortcut around missing state. See [deployment recovery](troubleshooting.md#deployment-and-access).

If retiring the service, review the stack resources and dependencies in CloudFormation before removing anything. The separately managed bucket, videos and cached objects have their own lifecycle.
