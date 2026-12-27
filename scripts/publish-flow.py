"""Publish only reviewed, independently authorized carousel art."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unicodedata

from settings import LOCAL, checked_session, installed_endpoint, settings

PREFIX = "_tmdb/owned-v1/"
DECODER = LOCAL / "node_modules/jpeg-js"
TARGET = PREFIX + "index.json"
MAX_JPEG = 8 * 1024 * 1024
SHA = re.compile("[a-f0-9]{64}")
JPEG = re.compile(r"[a-zA-Z0-9_-]+\.jpg")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    if path.resolve() != path or not path.is_file() or path.stat().st_nlink != 1:
        sys.exit("Missing or linked artwork file. Check the owned manifest and rerender.")
    if path.suffix == ".jpg" and path.parent.name == "flow-v2" and path.stat().st_size > MAX_JPEG:
        sys.exit("Oversized texture JPEG.")
    return path.read_bytes()


def save(path, data):
    if path.resolve() != path:
        sys.exit("Linked output refused.")
    tmp = tempfile.NamedTemporaryFile(dir=path.parent, delete=False)
    try:
        with tmp:
            tmp.write(data)
        Path(tmp.name).replace(path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def encode(value):
    return json.dumps(value, sort_keys=True, indent=2, allow_nan=False).encode()


def parse(raw):
    def unique(pairs):
        result = dict(pairs)
        if len(result) != len(pairs):
            sys.exit("Duplicate JSON property.")
        return result

    try:
        value = json.loads(raw.decode("utf-8-sig"), object_pairs_hook=unique)
    except ValueError:
        sys.exit("Invalid owned JSON.")
    if not isinstance(value, dict):
        sys.exit("Expected a JSON object.")
    return value


def plain(value, breaks=""):
    return (isinstance(value, str) and value.strip()
            and all(c in breaks or unicodedata.category(c) not in ("Cc", "Cs") for c in value))


def check_manifest(manifest):
    titles = manifest.get("titles")
    if (manifest.get("source") != "owned" or set(manifest) - {"source", "titles", "videos"}
            or not isinstance(titles, dict) or not titles):
        sys.exit("Invalid owned manifest.")
    for identifier, item in titles.items():
        if not isinstance(item, dict) or item.get("allowTransform") is not True:
            sys.exit("Missing rights confirmation.")
        if (not re.fullmatch("[a-zA-Z0-9_-]+", identifier) or not plain(item.get("title"))
                or set(item) - {"title", "poster", "sha256", "allowTransform", "overview", "backdrop"}):
            sys.exit("Invalid title identifier, title or field.")
        if "overview" in item:
            text = item["overview"]
            if not plain(text, "\r\n") or len(text) > 2000:
                sys.exit("Expected 1 to 2000 plain-text overview characters.")
        if "backdrop" in item:
            bg = item["backdrop"]
            if (not isinstance(bg, dict) or set(bg) - {"file", "sha256", "allowPublish"}
                    or not isinstance(bg.get("allowPublish", False), bool)):
                sys.exit("Invalid backdrop fields or permission.")
    videos = manifest.get("videos")
    if not isinstance(videos, dict) or not videos:
        sys.exit("Expected video keys mapped to approved titles.")
    for key, identifier in videos.items():
        if (not plain(key) or key.startswith("_tmdb/") or "\\" in key
                or not key.lower().endswith((".mp4", ".m4v", ".mkv"))
                or any(p in ("", ".", "..") for p in key.split("/"))
                or not isinstance(identifier, str) or identifier not in titles):
            sys.exit("Invalid video key or missing title.")


def artwork(cache, item, field):
    name, expected = item.get(field), item.get("sha256")
    if (not isinstance(name, str) or not JPEG.fullmatch(name) or Path(name).is_reserved()
            or not isinstance(expected, str) or not SHA.fullmatch(expected)):
        sys.exit("Invalid artwork filename or SHA-256.")
    path = cache / "images" / name
    if field == "file" and path.is_file() and path.stat().st_size > MAX_JPEG:
        sys.exit("Oversized backdrop JPEG.")
    if digest(read(path)) != expected:
        sys.exit("Artwork changed after approval.")
    return path


def validate_jpeg(data, width, height):
    # Use the renderer's pinned decoder, with strict limits and no recovery.
    script = """
    const jpeg = require(process.argv[1])
    const input = require('node:fs').readFileSync(0)
    const image = jpeg.decode(input, {useTArray:true, tolerantDecoding:false,
                                     maxResolutionInMP:1, maxMemoryUsageInMB:64})
    if (image.width !== +process.argv[2] || image.height !== +process.argv[3]) process.exit(1)
    """
    if (len(data) > MAX_JPEG or not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9")
            or subprocess.run(["node", "-e", script, str(DECODER),
                               str(width), str(height)], input=data, capture_output=True).returncode):
        sys.exit(f"Expected a valid {width} x {height} JPEG. Check the image and local tools.")


def backdrops(cache, manifest):
    result = {}
    for item in manifest["titles"].values():
        if "backdrop" in item:
            bg = item["backdrop"]
            path = artwork(cache, bg, "file")
            name = bg["sha256"] + ".jpg"
            if name not in result:
                validate_jpeg(read(path), 1280, 720)
                result[name] = path
    return result


def build(cache):
    raw = read(cache / "index.json")
    manifest = parse(raw)
    check_manifest(manifest)
    receipt = parse(read(cache / "render.json"))
    if digest(raw) != receipt.get("manifest") or not isinstance(receipt.get("textures"), dict):
        sys.exit("Expected a freshly rendered owned manifest.")
    files = {PREFIX + "images/" + name: path for name, path in backdrops(cache, manifest).items()}
    titles, blocked = {}, []
    for identifier, item in manifest["titles"].items():
        artwork(cache, item, "poster")
        output = receipt["textures"].get(item["sha256"])
        if not isinstance(output, str) or not SHA.fullmatch(output):
            sys.exit("Invalid texture receipt.")
        file = cache / "flow-v2" / (output + ".jpg")
        key = PREFIX + "flow-v2/" + file.name
        if key not in files:
            data = read(file)
            if digest(data) != output:
                sys.exit("Texture changed after rendering.")
            validate_jpeg(data, 880, 960)
            files[key] = file
        title = {"title": item["title"], "poster": key}
        if "overview" in item:
            title["overview"] = item["overview"]
        if "backdrop" in item:
            bg = item["backdrop"]
            title["backdrop"] = PREFIX + "images/" + bg["sha256"] + ".jpg"
            if not bg.get("allowPublish"):
                blocked.append(identifier)
        titles[identifier] = title
    index = {"source": "owned", "titles": titles, "videos": manifest["videos"]}
    return index, files, sorted(blocked), digest(raw)


def prepare(cache):
    index, files, blocked, _ = build(cache)
    if blocked:
        sys.exit("Missing backdrop publication permission.")
    return index, files


def asset_bytes(key, path):
    data = read(path)
    if digest(data) != Path(key).stem:
        sys.exit("Asset changed after validation.")
    return data


def offline(cache, index, files, blocked, manifest):
    assets = {}
    for key, path in files.items():
        assets[key] = {"bytes": len(asset_bytes(key, path)), "sha256": Path(key).stem,
                       "titles": sorted(k for k, t in index["titles"].items()
                                        if key in (t["poster"], t.get("backdrop")))}
    lengths = {k: len(t.get("overview", "")) for k, t in index["titles"].items()}
    plan = {"mode": "offline", "destinationVerified": False, "manifest": manifest,
            "index": index, "assets": assets, "overviewLengths": lengths,
            "missingBackdropApprovals": blocked}
    save(cache / "flow-v2-offline-preview.json", encode(plan))
    print(f"Offline only. {len(assets)} assets, {len(blocked)} missing backdrop approvals. Destination unchecked.")


def protect(previous, index):
    if (set(previous) != {"source", "titles", "videos"} or previous["source"] != "owned"
            or not isinstance(previous["videos"], dict) or not isinstance(previous["titles"], dict)):
        sys.exit("Unexpected existing index.")
    for key, identifier in previous["videos"].items():
        if not isinstance(identifier, str) or index["videos"].get(key) != identifier:
            sys.exit("Existing video omitted or reassigned.")
    for identifier, title in previous["titles"].items():
        if (identifier not in index["titles"] or not isinstance(title, dict)
                or set(title) - set(index["titles"][identifier])):
            sys.exit("Existing title or metadata omitted.")


def publish(client, cfg, cache, index, files, manifest, live):
    bucket = cfg["bucket"]

    def inventory():
        pages = client.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=PREFIX)
        return {o["Key"]: o["ETag"] for page in pages for o in page.get("Contents", [])}

    remote = inventory()
    old = remote.get(TARGET)
    backup = None
    if old is not None:
        backup = client.get_object(Bucket=bucket, Key=TARGET, IfMatch=old)["Body"].read()
        protect(parse(backup), index)
        save(cache / ("previous-" + digest(backup) + ".json"), backup)
    checks = {k: hashlib.md5(asset_bytes(k, p)).hexdigest() for k, p in files.items()}
    if any(k in remote and remote[k].strip('"') != v for k, v in checks.items()):
        sys.exit("Conflicting existing artwork.")
    pending = sorted(set(files) - set(remote))
    plan = {"mode": "connected", "target": cfg, "index": index, "previous": old,
            "backup": digest(backup) if backup is not None else None, "pending": pending,
            "retained": sorted(set(remote) - {TARGET}), "manifest": manifest}
    preview = cache / "flow-v2-preview.json"
    if not live:
        save(preview, encode(plan))
        print(len(pending), "new artwork files. Review the local plan before publishing.")
        return
    if read(preview) != encode(plan):
        sys.exit("Plan changed. Review a fresh preview.")
    for key in pending:
        client.put_object(Bucket=bucket, Key=key, Body=asset_bytes(key, files[key]),
                          ContentType="image/jpeg", IfNoneMatch="*")
    verified = inventory()
    if any(verified.get(k, "").strip('"') != v for k, v in checks.items()):
        sys.exit("Artwork verification failed.")
    if verified.get(TARGET) != old or digest(read(cache / "index.json")) != manifest:
        sys.exit("Index or manifest changed. Review a fresh preview.")
    condition = {"IfMatch": old} if old is not None else {"IfNoneMatch": "*"}
    body = encode(index)
    client.put_object(Bucket=bucket, Key=TARGET, Body=body, ContentType="application/json", **condition)
    if client.get_object(Bucket=bucket, Key=TARGET)["Body"].read() != body:
        sys.exit("Index verification failed. Reconcile before retrying.")
    print("Verified artwork and owned index.")


def main():
    parser = argparse.ArgumentParser()
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--live", action="store_true")
    modes.add_argument("--offline", action="store_true")
    modes.add_argument("--brightness-inputs", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    cache = LOCAL / "owned"
    if args.brightness_inputs:
        manifest = parse(read(cache / "index.json"))
        check_manifest(manifest)
        print(json.dumps({name: path.name for name, path in backdrops(cache, manifest).items()}))
        return
    index, files, blocked, manifest = build(cache)
    if args.offline:
        return offline(cache, index, files, blocked, manifest)
    if blocked:
        sys.exit("Missing backdrop publication permission.")
    cfg = settings()
    if cfg.get("metadata") != "owned":
        sys.exit("Select owned mode before publishing.")
    if args.live:
        installed_endpoint(cfg)
    client = checked_session(cfg).client("s3")
    publish(client, cfg, cache, index, files, manifest, args.live)


if __name__ == "__main__":
    main()
