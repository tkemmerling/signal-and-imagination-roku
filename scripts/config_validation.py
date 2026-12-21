"""Offline configuration checks. Never echo input in diagnostics."""
import json
from pathlib import Path
import re
import sys


# Required and format codes, pattern and actionable format message.
FIELDS = {
    "account": ("CFG101", "CFG102", r"[0-9]{12}", "a string containing exactly 12 digits"),
    "region": ("CFG103", "CFG104", r"[a-z]{2}(-[a-z]+)+-[0-9]+", "a lowercase region such as us-east-1"),
    "bucket": ("CFG105", "CFG106", r"[a-z0-9][a-z0-9-]{1,61}[a-z0-9]",
               "3 to 63 lowercase letters, digits or hyphens, starting and ending with a letter or digit"),
    "stack": ("CFG107", "CFG108", r"[a-zA-Z][a-zA-Z0-9-]{0,63}",
              "1 to 64 letters, digits or hyphens, starting with a letter"),
    "metadata": (None, "CFG109", r"off|tmdb|owned", "off, tmdb or owned"),
}
EXAMPLE = dict(account="000000000000", region="us-east-1", bucket="example-signal-library", stack="SignalLibrary")


def placeholder(key, value):
    return (value in ("REPLACE_ME", f"YOUR_{key.upper()}")
            or (key == "account" and value in ("YOUR_ACCOUNT_ID", EXAMPLE["account"]))
            or (key == "bucket" and value == "YOUR_BUCKET_NAME"))


def fail(*messages):
    lines = [f"[FAIL] {message}" for message in messages]
    if len(lines) > 1:
        lines.append(f"{len(lines)} configuration errors found.")
    raise SystemExit("\n".join(lines + ["See docs/configuration.md and docs/troubleshooting.md."])) from None


def reject_constant(_):
    raise ValueError


def load_config(path):
    try:
        if path.is_symlink() or path.parent.is_symlink() or path.parent.is_junction():
            fail("CFG002 Use a local configuration file and directory without links.")
        text = path.read_text(encoding="utf-8-sig")
    except FileNotFoundError:
        fail("CFG001 Configuration missing. Copy config.example.json to .local/config.json and complete it.")
    except UnicodeDecodeError:
        fail("CFG007 Save the configuration as UTF-8.")
    except OSError:
        fail("CFG002 Cannot read configuration. Check permissions and availability.")
    if not text.strip():
        fail("CFG003 Configuration is empty. Supply a JSON object.")

    errors = []

    def unique_object(pairs):
        obj = {}
        for key, value in pairs:
            if key in obj:
                label = f"field '{key}'" if key in FIELDS else "field"
                error = f"CFG006 Duplicate {label}. Keep only one entry."
                if error not in errors:
                    errors.append(error)
            else:
                obj[key] = value
        return obj

    try:
        cfg = json.loads(text, object_pairs_hook=unique_object, parse_constant=reject_constant)
    except json.JSONDecodeError as exc:
        fail(f"CFG004 Invalid JSON at line {exc.lineno}, column {exc.colno}. Check quotes, commas and braces.")
    except (ValueError, RecursionError):
        fail("CFG004 Invalid JSON. Check numbers and nesting.")
    if not isinstance(cfg, dict):
        fail("CFG005 Configuration must be a single JSON object.")
    if cfg.keys() - FIELDS.keys():
        errors.append("CFG008 Unsupported fields. Use only the fields in config.example.json.")

    example = all(cfg.get(key) == value for key, value in EXAMPLE.items())
    if example:
        errors.append("CFG203 Fictional documentation target. Replace the example values.")
    for key, (missing, invalid, pattern, expected) in FIELDS.items():
        if key not in cfg:
            if missing:
                errors.append(f"{missing} The {key} field is required.")
            continue
        value = cfg[key]
        if isinstance(value, str):
            if missing and not value.strip():
                errors.append(f"{missing} The {key} field is required.")
                continue
            if value != value.strip():
                errors.append(f"CFG110 Remove leading or trailing whitespace from {key}.")
                continue
            if placeholder(key, value):
                if not (example and key == "account"):
                    errors.append(f"CFG201 Replace the placeholder in {key}.")
                continue
        if not isinstance(value, str) or not re.fullmatch(pattern, value):
            errors.append(f"{invalid} {key.capitalize()} must be {expected}.")
    if errors:
        fail(*errors)
    if cfg["bucket"] == EXAMPLE["bucket"]:
        print("[WARN] CFG202 Bucket matches the documentation example. Confirm your intended bucket.", file=sys.stderr)
    return cfg


def preview(cfg, *, show_target=False):
    print("[PASS] Configuration validated locally.")
    print("[PASS] JSON structure, required fields, account, region, bucket and stack formats.")
    if show_target:
        for key in EXAMPLE:
            print(f"{key} = {cfg[key]}")
    else:
        print("Target details hidden. Use -ShowTarget with deploy-api.ps1 for private review.")
    if "metadata" not in cfg:
        print("[INFO] Metadata omitted. Defaulting to off.")
    else:
        print("Metadata mode:", cfg["metadata"])
    print("AWS credentials, ownership and availability were not checked. No AWS or Roku connection attempted.")


if __name__ == "__main__":
    config = load_config(Path(__file__).resolve().parents[1] / ".local/config.json")
    if sys.argv[1:] == ["--mode"]:
        print(config.get("metadata", "off"))
    elif sys.argv[1:] in ([], ["--show-target"]):
        preview(config, show_target=bool(sys.argv[1:]))
    else:
        raise SystemExit("Expected --mode, --show-target or no arguments.")
