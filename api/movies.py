import hashlib
import hmac
import json
import os
import re
import unicodedata
import time

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError


EXTENSIONS = (".mp4", ".m4v", ".mkv")
CACHE_PREFIX = "_tmdb/"
S3 = boto3.client("s3", config=Config(signature_version="s3v4"))


def response(status, payload):
    return {
        "statusCode": status,
        "headers": {"content-type": "application/json", "cache-control": "no-store"},
        "body": json.dumps(payload),
    }


def movie_key(key):
    return (
        isinstance(key, str)
        and not key.startswith(CACHE_PREFIX)
        and key.lower().endswith(EXTENSIONS)
        and all(part not in ("", ".", "..") for part in key.split("/"))
    )


def title_words(text):
    normalized = unicodedata.normalize("NFKD", text.casefold())
    unaccented = "".join(char for char in normalized if not unicodedata.combining(char))
    return re.findall(r"[^\W_]+", unaccented)


def list_collections(bucket):
    pages = S3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Delimiter="/")
    return [
        item["Prefix"][:-1]
        for page in pages
        for item in page.get("CommonPrefixes", [])
        if item["Prefix"] != CACHE_PREFIX
    ]


def attach_metadata(bucket, movies, mode):
    # Require both the deployed option and an explicit client request.
    if mode not in ("tmdb", "owned") or os.environ.get("METADATA_MODE") != mode:
        return
    prefix = CACHE_PREFIX + mode + "-v1/"
    try:
        data = S3.get_object(Bucket=bucket, Key=prefix + "index.json")
        index = json.loads(data["Body"].read())
    except (ClientError, ValueError, TypeError, KeyError):
        return
    if not isinstance(index, dict) or index.get("source") != mode:
        return
    titles, videos = index.get("titles"), index.get("videos")
    if not isinstance(titles, dict) or not isinstance(videos, dict):
        return
    if mode == "tmdb":
        acquired = index.get("acquired")
        now = int(time.time())
        # Stop serving before the 150-day S3 expiration, including URL lifetime.
        if type(acquired) is not int or not 0 <= now - acquired < 149 * 86400:
            return
    for movie in movies:
        identifier = videos.get(movie["key"])
        if not isinstance(identifier, str):
            continue
        item = titles.get(identifier)
        if not isinstance(item, dict) or not isinstance(item.get("title"), str):
            continue
        metadata = {"id": identifier, "title": item["title"]}
        for field in ("overview", "release_date", "us_rating"):
            if isinstance(item.get(field), str):
                metadata[field] = item[field]
        for field in ("genres", "cast", "directors"):
            values = item.get(field)
            if isinstance(values, list) and all(isinstance(v, str) for v in values):
                metadata[field] = values
        for field in ("runtime", "vote_count", "vote_average"):
            if type(item.get(field)) in (int, float):
                metadata[field] = item[field]
        for kind in ("poster", "backdrop"):
            key = item.get(kind)
            folder = "flow-v2/" if mode == "owned" and kind == "poster" else "images/"
            allowed = re.escape(prefix + folder) + r"[a-f0-9]{64}\.jpg"
            if isinstance(key, str) and re.fullmatch(allowed, key):
                metadata[kind] = S3.generate_presigned_url(
                    "get_object", Params={"Bucket": bucket, "Key": key}, ExpiresIn=3600
                )
                if folder == "flow-v2/":
                    metadata["flow"] = 2
        movie["tmdb"] = metadata


def list_movies(bucket, cursor, query, collection, include_metadata=False):
    terms = title_words(query)
    options = {"Bucket": bucket, "MaxKeys": 1000 if terms or not collection else 120}
    if collection:
        options["Prefix"] = collection + "/"
    movies = []
    next_cursor = cursor
    for page_number in range(3):
        if next_cursor:
            options["ContinuationToken"] = next_cursor
        page = S3.list_objects_v2(**options)
        for item in page.get("Contents", []):
            key = item["Key"]
            if not item["Size"] or not movie_key(key):
                continue
            folder, separator, _ = key.partition("/")
            title = key.rsplit("/", 1)[-1].rsplit(".", 1)[0]
            if terms:
                searchable_title = " ".join(title_words(title))
                if not all(term in searchable_title for term in terms):
                    continue
            movies.append({"key": key, "title": title, "collection": folder if separator else ""})
        next_cursor = page.get("NextContinuationToken", "")
        if page_number < 2 and next_cursor and page["Contents"][-1]["Key"].startswith(CACHE_PREFIX):
            # Jump past the entire artwork prefix. '0' immediately follows '/' in S3 key order.
            options.pop("ContinuationToken", None)
            options["StartAfter"] = CACHE_PREFIX[:-1] + "0"
            next_cursor = ""
            continue
        if not next_cursor or len(movies) >= (120 if terms else 1):
            break
    payload = {"movies": movies, "next": next_cursor}
    if include_metadata and movies:
        attach_metadata(bucket, movies, include_metadata)
    if not cursor:
        payload["collections"] = list_collections(bucket)
    return response(200, payload)


def play_movie(bucket, key):
    if not movie_key(key):
        return response(400, {"error": "Select a valid video from the catalog."})
    target = {"Bucket": bucket, "Key": key}
    try:
        S3.head_object(**target)
    except ClientError as error:
        if error.response["Error"]["Code"] in ("403", "404", "AccessDenied", "NoSuchKey", "NotFound"):
            return response(404, {"error": "The selected video is unavailable."})
        raise
    url = S3.generate_presigned_url("get_object", Params=target, ExpiresIn=4 * 60 * 60)
    stream_format = "mkv" if key.lower().endswith(".mkv") else "mp4"
    return response(200, {"url": url, "format": stream_format})


def handler(event, _context):
    headers = {key.lower(): val for key, val in (event.get("headers") or {}).items()}
    scheme, _, token = headers.get("authorization", "").partition(" ")
    digest = hashlib.sha256(token.encode()).hexdigest()
    if scheme.lower() != "bearer" or not hmac.compare_digest(digest, os.environ["DEVICE_TOKEN_SHA256"]):
        return response(401, {"error": "Roku authentication required."})

    bucket = os.environ["MOVIE_BUCKET"]
    method = event["requestContext"]["http"]["method"]
    path = event["rawPath"]
    try:
        if method == "GET" and path == "/movies":
            params = event.get("queryStringParameters") or {}
            query = (params.get("q") or "").strip()
            if len(query) > 100 or (query and not any(char.isalnum() for char in query)):
                return response(400, {"error": "Enter up to 100 characters from a movie title."})
            collection = params.get("collection") or ""
            if "/" in collection or collection in (".", "..", CACHE_PREFIX.rstrip("/")):
                return response(400, {"error": "Select a top-level collection."})
            mode = params.get("metadata")
            return list_movies(bucket, params.get("cursor"), query, collection, mode if mode in ("tmdb", "owned") else False)
        if method == "POST" and path == "/play":
            try:
                body = json.loads(event.get("body") or "{}")
            except (ValueError, TypeError):
                return response(400, {"error": "Invalid playback request."})
            if not isinstance(body, dict):
                return response(400, {"error": "Invalid playback request."})
            return play_movie(bucket, body.get("key"))
    except ClientError as error:
        if error.response["Error"]["Code"] in ("InvalidArgument", "InvalidToken"):
            return response(400, {"error": "The page is no longer available. Reopen the channel."})
        return response(502, {"error": "S3 is unavailable. Try again shortly."})
    return response(404, {"error": "Unknown route."})
