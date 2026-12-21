"""Shared deployment checks. No network or credential lookup at import time."""
import json
from pathlib import Path
import re

import boto3
from botocore.exceptions import BotoCoreError, ClientError

from config_validation import load_config

LOCAL = Path(__file__).resolve().parents[1] / ".local"


def settings():
    return load_config(LOCAL / "config.json")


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
