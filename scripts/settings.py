"""Shared deployment checks. No network or credential lookup at import time."""
import json
from pathlib import Path
import re

import boto3
from botocore.exceptions import BotoCoreError, ClientError

LOCAL = Path(__file__).resolve().parents[1] / ".local"


def settings():
    try:
        cfg = json.loads((LOCAL / "config.json").read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        raise SystemExit("Copy config.example.json to .local/config.json and fill in all fields.") from None
    patterns = {
        "bucket": r"[a-z0-9][a-z0-9-]{1,61}[a-z0-9]",
        "region": r"[a-z]{2}(-[a-z]+)+-[0-9]+",
        "stack": r"[a-zA-Z][a-zA-Z0-9-]{0,63}",
        "account": r"[0-9]{12}",
    }
    if isinstance(cfg, dict) and "metadata" in cfg:
        patterns["metadata"] = "off|tmdb|owned"
    if not isinstance(cfg, dict) or cfg.keys() != patterns.keys():
        raise SystemExit("Use only the fields in config.example.json.")
    for key, pattern in patterns.items():
        if not isinstance(cfg[key], str) or not re.fullmatch(pattern, cfg[key]):
            raise SystemExit(f"Invalid {key} in .local/config.json. See README.md.")
    return cfg


def checked_session(cfg):
    """Bind all writes to an explicitly selected account and bucket."""
    try:
        session = boto3.Session(region_name=cfg["region"])
        if session.client("sts").get_caller_identity()["Account"] != cfg["account"]:
            raise SystemExit("AWS account mismatch. Check AWS_PROFILE.")
        result = session.client("s3").head_bucket(
            Bucket=cfg["bucket"], ExpectedBucketOwner=cfg["account"])
        if result.get("BucketRegion") != cfg["region"]:
            raise SystemExit("Bucket region mismatch. Check .local/config.json.")
        return session
    except (BotoCoreError, ClientError):
        raise SystemExit("Cannot verify AWS credentials, region or bucket ownership. Check your profile and bucket access.") from None


def validate_endpoint(value, region):
    pattern = r"https://[a-z0-9]+\.execute-api\." + re.escape(region) + r"\.amazonaws\.com"
    if not isinstance(value, str) or not re.fullmatch(pattern, value):
        raise SystemExit("Expected the regional HTTPS API Gateway origin from deployment.")
    return value


def deployment_target(cfg):
    # Metadata is an updateable option, never part of the AWS resource identity.
    return {key: value for key, value in cfg.items() if key != "metadata"}


def installed_endpoint(cfg, *, updating=False):
    try:
        record = json.loads((LOCAL / "deployment.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        raise SystemExit("Missing or invalid .local/deployment.json. Deploy the API first.") from None
    if not isinstance(record, dict) or record.get("target") != deployment_target(cfg):
        raise SystemExit("Deployment target differs from the current configuration.")
    if not updating and record.get("metadata", "off") != cfg.get("metadata", "off"):
        raise SystemExit("Deploy the selected metadata mode before sideloading.")
    return validate_endpoint(record.get("endpoint"), cfg["region"])
