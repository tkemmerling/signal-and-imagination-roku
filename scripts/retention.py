"""Verify an operator-managed cache boundary without modifying S3 settings."""
import sys

from botocore.exceptions import ClientError

MANAGED = "_tmdb/tmdb-v1/"


def verify_retention(s3, bucket):
    # Never create or replace operator lifecycle rules.
    if s3.get_bucket_versioning(Bucket=bucket).get("Status") is not None:
        sys.exit("TMDB publishing requires a never-versioned bucket. Leave existing bucket settings intact.")
    try:
        rules = s3.get_bucket_lifecycle_configuration(Bucket=bucket)["Rules"]
    except ClientError as error:
        raise SystemExit("Cannot verify the managed prefix lifecycle. Check the rule and read permissions.") from error
    for rule in rules:
        scope = rule.get("Filter", {"Prefix": rule.get("Prefix")})
        if (rule.get("Status") == "Enabled" and scope == {"Prefix": MANAGED}
                and rule.get("Expiration") == {"Days": 150}):
            return
    sys.exit("Missing dedicated 150-day expiration rule for " + MANAGED)
