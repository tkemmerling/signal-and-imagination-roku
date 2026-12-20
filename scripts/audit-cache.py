"""Read-only counts. File age is a warning signal, never proof of acquisition."""
import argparse
from collections import Counter
import time

from settings import LOCAL, checked_session, settings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--s3", action="store_true", help="Include remote versions and managed lifecycle checks")
    args = parser.parse_args()
    stats = Counter()
    cutoff = time.time() - 150 * 86400
    for path in (LOCAL / "tmdb").rglob("*"):
        if path.is_file() and path.name not in ("overrides.json", "plan-v1.json", "unmatched-v1.json"):
            stats["local legacy or unknown"] += 1
            if path.stat().st_mtime <= cutoff:
                stats["local older than 150 days"] += 1
    print("Local legacy inventory complete. Local timestamps are not acquisition dates.")
    if args.s3:
        cfg = settings()
        client = checked_session(cfg).client("s3")
        pages = client.get_paginator("list_object_versions").paginate(Bucket=cfg["bucket"], Prefix="_tmdb/")
        for page in pages:
            for item in page.get("Versions", []):
                key = item["Key"]
                category = "managed" if key.startswith("_tmdb/tmdb-v1/") else (
                    "owned" if key.startswith("_tmdb/owned-v1/") else "legacy or unknown")
                stats["S3 " + category] += 1
                if not item["IsLatest"]:
                    stats["S3 noncurrent"] += 1
                if category != "owned" and item["LastModified"].timestamp() <= cutoff:
                    stats["S3 older than 150 days for review"] += 1
        print(dict(stats))
        if cfg.get("metadata") == "tmdb":
            from retention import verify_retention
            verify_retention(client, cfg["bucket"])
            print("Managed prefix lifecycle check passed.")
    else:
        print(dict(stats))
    print("Review all unknown acquisition dates and retained copies separately. Nothing deleted.")


if __name__ == "__main__":
    main()
