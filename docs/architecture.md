# Architecture

[Project overview](../README.md) / Architecture

## Playback path

```mermaid
sequenceDiagram
    actor Viewer
    participant Roku as Roku app
    participant API as API Gateway and Lambda
    participant S3 as Private S3 bucket
    Viewer->>Roku: Unlock locally
    Roku->>API: GET /movies with bearer token
    API->>S3: List videos and read optional metadata
    API-->>Roku: Catalog page, artwork links and cursor
    opt Artwork present
        Roku->>S3: Fetch signed artwork
    end
    Viewer->>Roku: Choose a file version
    Roku->>API: POST /play with exact object key
    API->>S3: Check that the object exists
    API-->>Roku: Signed playback link and format
    Roku->>S3: Request video directly
    S3-->>Roku: Media bytes
```

The [scene](../components/PrivateChannelScene.brs) loads device settings after unlock. [MovieApiTask](../components/MovieApiTask.brs) runs HTTPS requests off the render thread. The [handler](../api/movies.py) checks the credential digest before dispatching either route. It excludes empty catalog entries and the reserved `_tmdb/` prefix. It rejects empty, dot and parent path segments in video keys.

## API contract

Both routes require a bearer token. The app loads the catalog after PIN unlock. Lambda compares a digest of the device token with the configured hash.

| Request | Response |
| --- | --- |
| `GET /movies` | `movies`, a `next` cursor and first-page `collections`. Optional `q`, `collection`, `cursor` and `metadata` |
| `POST /play` with a JSON `key` field | A freshly signed `url` and stream `format` after validating the key and checking the object |

The Roku follows cursors until `next` is empty. Artwork URLs request a one-hour lifetime and playback URLs request four hours. The client checks catalog age during navigation and on return from playback, with a 50-minute refresh threshold. Reopen the channel to request a fresh catalog after changes.


| Result | Meaning |
| --- | --- |
| 400 | Invalid search, collection, cursor or playback request |
| 401 | Missing or rejected API credential |
| 404 | Unknown route or unavailable playback object |
| 502 | S3 operation failed |

The first page lists top-level collections. Only matching client and service modes (`tmdb` or `owned`) read a metadata index. Legacy flow flags and unknown options fall back to filenames. The service keeps the existing `tmdb` response field for both sources to preserve version grouping and playback identity. TMDB mode never selects projected textures. The service reports MKV as `mkv` and MP4 or M4V as `mp4`. It does no transcoding.

## Where data lives

| Location | Data and access |
| --- | --- |
| Windows checkout | Private deployment settings, protected credentials, operator previews and optional independently licensed artwork |
| Roku package | API origin, bearer credential, UI assets and optional backdrop measurements. Treat the package as private. |
| Roku registry | Salted PIN record, lockout state, history, watched keys and ratings. These stay on the device. |
| AWS | The stack holds the service and credential digest. Lambda can list and read the configured bucket. Videos and optional metadata live in S3. |
| TMDB | The optional importer sends title searches and requests artwork. The Roku reads cached assets from S3. The optional TMDB index expires for serving at 149 days. See [retention controls](tmdb-setup.md#rights-and-retention). |

## File identity and history

A metadata identifier can group versions under one poster. The exact case-sensitive S3 key identifies each playable file. Changing the key can detach existing history. A thumbs up adds that version to Favorites. Clearing the rating or choosing thumbs down removes it from Favorites while keeping the file in the library.

[Progress](../components/MovieProgress.brs) becomes eligible at five seconds. Normal checkpoints are throttled for 15 seconds after a save. Pause and Back force an eligible save. Only the player's finished state marks a version watched and removes its resume entry.

For the projected artwork layout, see [carousel textures](../scripts/carousel.md). For credential handling, see [security guidance](../SECURITY.md).
