# Operator-authorized carousel artwork

Set [metadata mode](../docs/configuration.md#metadata-modes) to `owned` and deploy it. Only use files you can transform and publish. Never point this workflow at a TMDB cache. Rights declarations document operator approval and cannot establish legal ownership.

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

## Render and review

Install [local tools](../docs/installation.md#set-up-the-tools) first.

```powershell
node scripts/render-flow.cjs
python scripts/publish-flow.py
```

Review `.local/owned/flow-v2-preview.json`. Only then use `python scripts/publish-flow.py --live` to write verified textures under `_tmdb/owned-v1/flow-v2/` and conditionally update the owned index. Changed inputs require a fresh render or preview. Publication expects single-part MD5 ETags. A conflict stops publication. No legacy texture or TMDB input is used.

## Texture layout

Each JPEG contains 15 views in five columns and three rows. Each 176 by 320 view includes a reflection. The front view is index 7. Roku draws one 148 by 269 panel at a time and changes the crop as the cover moves. Keep the renderer, API, XML and BrightScript offsets aligned. Use a new prefix for incompatible formats.
