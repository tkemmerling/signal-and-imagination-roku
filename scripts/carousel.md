# Operator-authorized carousel artwork

Set [metadata mode](../docs/configuration.md#metadata-modes) to `owned` locally. Offline preparation needs no deployment. Only use files you can transform and publish. Never point this workflow at a TMDB cache. Rights declarations document operator approval and cannot establish legal ownership.

## Prepare the manifest

Place a JPEG at `.local/owned/images/example.jpg`. Compute its SHA-256 in PowerShell.

```powershell
(Get-FileHash -Algorithm SHA256 .local/owned/images/example.jpg).Hash.ToLowerInvariant()
```

Create `.local/owned/index.json`. Replace the example key and digest. Set `allowTransform` to true only after confirming rights for that file. Map alternate video keys to the same identifier to group versions.

```json
{
  "source": "owned",
  "videos": {"Movies/Example (2024).mp4": "example"},
  "titles": {
    "example": {
      "title": "Example",
      "poster": "example.jpg",
      "sha256": "replace-with-lowercase-sha256",
      "allowTransform": false
    }
  }
}
```

Use simple filenames with letters, digits, underscores or hyphens and a lowercase `.jpg` suffix. All posters must pass validation before rendering. The renderer checks the approved bytes again and records source and output hashes in `render.json`.

Use identifiers containing ASCII letters, digits, underscores or hyphens. Match video keys exactly, including case and extension (`.mp4`, `.m4v` or `.mkv`). Leave filename-only videos out of the mapping. The publisher rejects duplicate JSON properties, unknown manifest fields, linked files and invalid paths.

## Optional artwork and synopsis

Add either or both of these fields inside a title alongside `poster`. Omit unused fields.

```json
{
  "overview": "Opening line.\n\nA second paragraph.",
  "backdrop": {
    "file": "sky.jpg",
    "sha256": "replace-with-lowercase-sha256",
    "allowPublish": false
  }
}
```

Use 1 to 2,000 Unicode characters of nonblank plain text. Paragraph breaks are preserved. Place the 1280 x 720 JPEG in the same images folder and verify its own digest. Backdrops and 880 x 960 texture sheets are limited to 8 MiB each. Leave `allowPublish` false or absent for local review. Set it to Boolean true only with permission to publish that image. Review rights for all text and artwork separately before transfer.

## Offline preparation

Use the [local tools](../docs/installation.md#set-up-the-tools) and a valid local configuration for rendering.

```powershell
node scripts/render-flow.cjs
python scripts/publish-flow.py --offline
./scripts/measure-backdrops.ps1
```

Rerender after any manifest edit, even a text or permission change. The renderer binds the receipt to the complete manifest. The publisher checks the receipt, sources, output hashes and JPEG dimensions. Review `.local/owned/flow-v2-offline-preview.json` for the proposed index, shared assets, sizes, hashes, synopsis lengths and missing backdrop approvals. Offline preview skips AWS configuration and destination checks. It cannot authorize a write.

Measurement rebuilds `backdrop-levels.json` using the served hash filename for each referenced backdrop. Legacy `w1280-*.jpg` files still work. Unrelated hash-named files are ignored. Resolve measurement errors before packaging. Only the brightness map goes into the channel package. Keep all working files private.

## Connected review and publication

The following operations require separate authorization. Confirm the isolated target, deployed owned mode and exact playable media inventory first. The artwork publisher does not transfer or verify video files.

1. Run `python scripts/publish-flow.py` **only with AWS read access approved**. It lists the owned prefix and reads any current index under its ETag. Review `.local/owned/flow-v2-preview.json`, including the target, pending artwork, retained keys and complete replacement index. Compare it with the private `previous-<sha256>.json` backup when present. Omitted titles, lost fields and omitted or reassigned video keys stop publication.
2. After explicit write approval, run `python scripts/publish-flow.py --live`. It checks the connected plan again, creates missing JPEGs under `_tmdb/owned-v1/flow-v2/` and `_tmdb/owned-v1/images/` with create-only conditions, and verifies single-part MD5 ETags. Identical files are reused. A conflict stops the operation.
3. The publisher conditionally creates or replaces `_tmdb/owned-v1/index.json` and reads it back for byte comparison. No objects are deleted. On a conflict, timeout or verification failure, stop and reconcile the current index and artwork against the backup and plan. Obtain a new preview and approval before retrying or restoring any previous index. Never overwrite a newer index unconditionally.

## Texture layout

Each JPEG contains 15 views in five columns and three rows. Each 176 by 320 view includes a reflection. The front view is index 7. Roku draws one 148 by 269 panel at a time and changes the crop as the cover moves. Keep the renderer, API, XML and BrightScript offsets aligned. Use a new prefix for incompatible formats.
