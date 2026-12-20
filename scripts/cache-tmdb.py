"""Preview the private TMDB cache, then publish verified images before the index."""
import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import uuid
import time
import unicodedata

import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

from retention import MANAGED, verify_retention
from settings import checked_session, settings, installed_endpoint

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / ".local/tmdb"
PREFIX = "_tmdb/"
INDEX = MANAGED + "index.json"
NOTICE = "This product uses the TMDB API but is not endorsed or certified by TMDB."


def normalize(title):
    text = unicodedata.normalize("NFKD", title.casefold().replace("&", " and "))
    return "".join(char for char in text if char.isalnum())


def identify(key):
    for part in reversed(key.split("/")[-2:]):
        match = re.match(r"^(.+?)\s+\(((?:19|20)\d\d)\)", part)
        if match:
            return match.groups()
    return None


def match_id(results, title, year):
    candidates = {
        item["id"] for item in results
        if (item.get("release_date") or "")[:4] == year
        and normalize(title) in (normalize(item["title"]), normalize(item.get("original_title") or ""))
    }
    return next(iter(candidates)) if len(candidates) == 1 else None


def save_json(path, value):
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(value, ensure_ascii=False), encoding="utf-8")
    temp.replace(path)


def fetch_title(session, token, title, year, movie_id=None):
    def api(path, **params):
        time.sleep(0.25)
        result = session.get("https://api.themoviedb.org/3/" + path, params=params,
                             headers={"Authorization": "Bearer " + token}, timeout=25)
        result.raise_for_status()
        return result.json()

    if movie_id is None:
        search = api("search/movie", query=title, primary_release_year=year)
        movie_id = match_id(search["results"], title, year)
        if not movie_id or search["total_pages"] > 1:
            return None
    details = api(f"movie/{movie_id}", append_to_response="credits,release_dates")
    record = {name: details.get(name) for name in (
        "id", "title", "release_date", "overview", "runtime", "vote_average", "vote_count"
    )}
    record["genres"] = [g["name"] for g in details["genres"]]
    record["cast"] = [person["name"] for person in details["credits"]["cast"][:8]]
    record["directors"] = [p["name"] for p in details["credits"]["crew"] if p["job"] == "Director"]
    record["us_rating"] = next((release["certification"]
        for region in details["release_dates"]["results"] if region["iso_3166_1"] == "US"
        for release in region["release_dates"] if release.get("certification")), None)
    for kind in ("poster", "backdrop"):
        path = details.get(kind + "_path")
        if isinstance(path, str) and re.fullmatch(r"/[\w-]+\.jpg", path):
            record[kind] = path
    return record


def publish(s3, bucket, session, index, condition):
    verify_retention(s3, bucket)
    run_id = uuid.uuid4().hex
    images = {}
    for record in index["titles"].values():
        for kind, size in (("poster", "w500"), ("backdrop", "w1280")):
            path = record.pop(kind, None)
            if not path:
                continue
            source = size + path
            if source not in images:
                image = session.get("https://image.tmdb.org/t/p/" + source,
                                    timeout=30, allow_redirects=False)
                if image.status_code == 404:
                    continue
                image.raise_for_status()
                data = image.content
                if image.status_code != 200 or not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9"):
                    raise ValueError("Invalid TMDB JPEG. Index unchanged.")
                # New key per acquisition, even if the provider kept the original name.
                name = hashlib.sha256((run_id + source).encode()).hexdigest()
                key = MANAGED + "images/" + name + ".jpg"
                s3.put_object(Bucket=bucket, Key=key, Body=data, ContentType="image/jpeg",
                              IfNoneMatch="*", CacheControl="no-store")
                images[source] = key
            record[kind] = images[source]
    s3.put_object(Bucket=bucket, Key=INDEX, Body=json.dumps(index).encode(),
                  ContentType="application/json", CacheControl="no-store", **condition)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live", action="store_true")
    args = parser.parse_args()
    cfg = settings()
    if cfg.get("metadata") != "tmdb":
        sys.exit("Enable TMDB explicitly in .local/config.json first.")
    if args.live:
        installed_endpoint(cfg)
    token = os.getenv("TMDB_READ_TOKEN", "").strip()
    if not token:
        sys.exit("Set TMDB_READ_TOKEN or run scripts/save-tmdb-token.ps1.")
    bucket = cfg["bucket"]
    s3 = checked_session(cfg).client("s3")
    groups = defaultdict(list)
    review = []
    condition = {"IfNoneMatch": "*"}
    for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket):
        for item in page.get("Contents", []):
            key = item["Key"]
            if key == INDEX:
                condition = {"IfMatch": item["ETag"]}
            if key.startswith(PREFIX) or not item["Size"] or not key.lower().endswith((".mp4", ".mkv", ".m4v")):
                continue
            identity = identify(key)
            if identity:
                groups[identity].append(key)
            else:
                review.append(key)

    CACHE.mkdir(parents=True, exist_ok=True)
    override_file = CACHE / "overrides.json"
    overrides = json.loads(override_file.read_text(encoding="utf8")) if override_file.exists() else {}
    if not isinstance(overrides, dict) or any(type(v) is not int or v <= 0 for v in overrides.values()):
        sys.exit("Overrides must map titles to positive integer IDs.")
    session = requests.Session()
    retries = Retry(total=4, backoff_factor=1, status_forcelist=[429, 500, 502, 503, 504])
    session.mount("https://", HTTPAdapter(max_retries=retries))
    acquired = int(time.time())
    videos, titles = {}, {}

    def lookup(identity):
        title, year = identity
        return fetch_title(session, token, title, year, overrides.get(f"{title} ({year})"))

    with ThreadPoolExecutor(max_workers=4) as pool:
        for keys, record in zip(groups.values(), pool.map(lookup, groups)):
            if record:
                movie_id = str(record["id"])
                titles[movie_id] = record
                videos.update(dict.fromkeys(keys, movie_id))
            else:
                review.extend(keys)

    # Persist only operator keys, target, precondition and a digest.
    # Provider responses stay in memory.
    save_json(CACHE / "unmatched-v1.json", sorted(review))
    if not videos:
        sys.exit("No verified matches. Skipping publication.")
    index = {"source": "tmdb", "notice": NOTICE, "titles": titles, "videos": videos}
    plan = {"target": cfg, "condition": condition, "keys": sorted(videos), "unmatched": sorted(review),
            "digest": hashlib.sha256(json.dumps(index, sort_keys=True).encode()).hexdigest()}
    preview = CACHE / "plan-v1.json"
    print(len(videos), "matches,", len(review), "unmatched.")
    print("This plan contains private media object names. Keep it local and out of version control.")
    if not args.live:
        save_json(preview, plan)
        print("Review .local/tmdb/plan-v1.json and unmatched-v1.json before --live.")
        return
    if not preview.exists() or json.loads(preview.read_text(encoding="utf8")) != plan:
        sys.exit("Target, catalog or metadata changed. Review a fresh preview.")
    index["acquired"] = acquired
    publish(s3, bucket, session, index, condition)
    print("Published fresh TMDB data under the managed prefix.")


if __name__ == "__main__":
    main()
