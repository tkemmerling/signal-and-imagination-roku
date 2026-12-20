# Optional TMDB metadata and artwork

[Installation](installation.md) / TMDB setup

**Optional.** The default `off` mode and the separate [owned mode](../scripts/carousel.md) need no TMDB account or logo. For this integration, set `metadata` to `tmdb`, [supply the approved logo](installation.md#supply-the-attribution-logo), deploy the selected mode and sideload the matching channel.

This product uses the TMDB API but is not endorsed or certified by TMDB. Keep the approved logo and attribution in **Settings > Credits**. Review [TMDB attribution and commercial licensing](https://developer.themoviedb.org/docs/faq) before using or redistributing data or images.

## Rights and retention

Review the [TMDB API terms](https://www.themoviedb.org/api-terms-of-use), especially sections 1 through 3. Use your own authorization. Commercial use requires a separate written agreement. On termination, stop using the service and promptly remove cached TMDB content as required by the terms.

The standard terms limit caching to six months and restrict derivatives. The importer fetches records afresh, holds provider responses in memory and uploads original JPEG bytes without rendering textures. Each live import uses new image keys and a dated index under `_tmdb/tmdb-v1/`. The API refuses undated, future or 149-day-old indexes. Existing signed artwork links request up to one hour. Refresh before day 149 to keep posters available.

### Storage preflight

Use a dedicated bucket that has never had versioning enabled. Do not suspend versioning on an existing library to satisfy this check. Use filename mode or owned artwork if the bucket is unsuitable. The importer checks `s3:GetBucketVersioning` and `s3:GetLifecycleConfiguration` before publishing. Lambda remains read-only.

An administrator must first inspect the exact prefix and approve a dedicated expiration rule. Expiration removes matching objects, including pre-existing ones. The following is **one rule** for an existing lifecycle configuration. Preserve other rules and never target the bucket root, media folders or the whole `_tmdb/` namespace.

```json
{
  "ID": "SignalTmdbCache",
  "Status": "Enabled",
  "Filter": {"Prefix": "_tmdb/tmdb-v1/"},
  "Expiration": {"Days": 150}
}
```

The tool never installs lifecycle rules. [S3 expiration is asynchronous](https://docs.aws.amazon.com/AmazonS3/latest/userguide/lifecycle-expire-general-considerations.html). Monitor overdue copies, rule changes, backups and replication separately. The serving cutoff is independent of physical removal. Avoid retaining provider responses elsewhere.

## Configure access

Obtain your own [API Read Access Token](https://developer.themoviedb.org/docs/authentication-application) from TMDB account settings. On Windows, save it with the masked form.

```powershell
& .\scripts\save-tmdb-token.ps1
```

The form saves `.local/tmdb.dpapi`. Alternatively supply `TMDB_READ_TOKEN` through your process environment. A saved token takes precedence. Keep it out of the Roku package and repository.

## Preview matches

With the [AWS target](configuration.md) configured, run the importer without `-Live`.

```powershell
& .\scripts\cache-tmdb.ps1
```

The preview reads S3 and queries TMDB. It writes `.local/tmdb/unmatched-v1.json` and, on success, `plan-v1.json` with target, operator video keys, index precondition and a digest. Inspect these privately. No provider title records or image bytes are written locally. Keep manual overrides in `.local/tmdb/overrides.json` as exact `Title (Year)` keys mapped to positive numeric IDs. Old cached records are ignored.

## Publish metadata

**Live writes.** After reviewing a successful preview, run the following with the same deployment, catalog and overrides.

```powershell
& .\scripts\cache-tmdb.ps1 -Live
```

The importer repeats lookups and rejects a changed plan, including changes in provider data. Preview again if necessary. Images are written before the conditional index update. An interrupted batch can leave unreferenced objects until expiration. Reopen the channel after success.

## Previous installations

Legacy local files, custom entries, overrides and older S3 artwork paths are preserved. They are never automatically republished or treated as fresh. Inventory them before enabling imports. The first command is offline. The second contacts AWS and requires `s3:ListBucketVersions`.

```powershell
python scripts/audit-cache.py
python scripts/audit-cache.py --s3
```

The audit reports counts without deleting anything. Modification time cannot prove an acquisition date. Separately identify provider material, investigate unknown dates and remove or refresh expired copies, including previous versions, according to your agreement. Protect original media, curated work and manual overrides. An expiration rule for the new prefix does not address old paths. Separate credentials, a changed mode or a new checkout do not purge historical copies.
