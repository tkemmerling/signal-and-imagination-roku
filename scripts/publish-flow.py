"""Publish only reviewed, independently authorized carousel art."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

from settings import LOCAL, checked_session, installed_endpoint, settings

PREFIX = "_tmdb/owned-v1/"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    if path.resolve() != path or not path.is_file():
        sys.exit("Missing or linked artwork file. Check the owned manifest and rerender.")
    return path.read_bytes()


def prepare(cache):
    raw = read(cache / "index.json")
    manifest = json.loads(raw.decode("utf-8-sig"))
    receipt = json.loads(read(cache / "render.json"))
    if manifest.get("source") != "owned" or digest(raw) != receipt["manifest"]:
        sys.exit("Expected a freshly rendered owned manifest.")
    titles, files = {}, {}
    for identifier, item in manifest["titles"].items():
        name = item.get("poster", "")
        if item.get("allowTransform") is not True or not re.fullmatch(r"[a-zA-Z0-9_-]+\.jpg", name):
            sys.exit("Missing rights confirmation or invalid filename.")
        original = digest(read(cache / "images" / name))
        if original != item["sha256"]:
            sys.exit("Poster changed after approval.")
        output = receipt["textures"][original]
        if not re.fullmatch("[a-f0-9]{64}", output):
            sys.exit("Invalid texture receipt.")
        file = cache / "flow-v2" / (output + ".jpg")
        if digest(read(file)) != output:
            sys.exit("Texture changed after rendering.")
        key = PREFIX + "flow-v2/" + file.name
        files[key] = file
        titles[identifier] = {"title": item["title"], "poster": key}
    videos = manifest["videos"]
    if not titles or not videos or any(v not in titles for v in videos.values()):
        sys.exit("Expected video keys mapped to approved titles.")
    return {"source": "owned", "titles": titles, "videos": videos}, files


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live", action="store_true")
    args = parser.parse_args()
    cfg = settings()
    if cfg.get("metadata") != "owned":
        sys.exit("Select owned mode before publishing.")
    cache = LOCAL / "owned"
    index, files = prepare(cache)
    if args.live:
        installed_endpoint(cfg)
    client = checked_session(cfg).client("s3")
    bucket = cfg["bucket"]
    target = PREFIX + "index.json"

    def inventory():
        pages = client.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=PREFIX)
        return {o["Key"]: o["ETag"] for page in pages for o in page.get("Contents", [])}

    remote = inventory()
    checks = {k: hashlib.md5(read(p)).hexdigest() for k, p in files.items()}
    for key in files:
        if key in remote and remote[key].strip('"') != checks[key]:
            sys.exit("Conflicting existing texture.")
    pending = sorted(set(files) - set(remote))
    plan = {"target": cfg, "index": index, "previous": remote.get(target), "pending": pending,
            "manifest": digest(read(cache / "index.json"))}
    preview = cache / "flow-v2-preview.json"
    if not args.live:
        preview.write_text(json.dumps(plan, indent=2), encoding="utf8")
        print(len(pending), "new textures. Review the local plan before publishing.")
        return
    if json.loads(read(preview)) != plan:
        sys.exit("Plan changed. Review a fresh preview.")
    for key in pending:
        data = read(files[key])
        if digest(data) != files[key].stem:
            sys.exit("Texture changed.")
        client.put_object(Bucket=bucket, Key=key, Body=data, ContentType="image/jpeg", IfNoneMatch="*")
    verified = inventory()
    if any(verified.get(k, "").strip('"') != v for k, v in checks.items()):
        sys.exit("Texture verification failed.")
    condition = {"IfMatch": remote[target]} if target in remote else {"IfNoneMatch": "*"}
    client.put_object(Bucket=bucket, Key=target, Body=json.dumps(index).encode(),
                      ContentType="application/json", **condition)
    print("Verified textures and published the owned index.")


if __name__ == "__main__":
    main()
