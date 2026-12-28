"""Validate project dependencies offline. Only the returned canonical bytes are approved."""
import hashlib
import json
from pathlib import Path
import re
import sys
import sysconfig

ROOT = Path(__file__).resolve().parents[1]
POLICY = ROOT / "tools/validation-policy.json"
MANIFEST = ROOT / "tools/wheel-manifest.json"
PINS = ROOT / "tools/requirements.txt"
DIRECT = ROOT / "requirements.txt"
CANDIDATE = ROOT / "tools/requirements-hashed.txt"
POLICY_SHA256 = "6154167014f2954560b415de311ca42d50f397b6f42b2f69afd139a61baae2e5"
FLAGS = ("--only-binary=:all:", "--require-hashes")
MESSAGES = (
    "Required dependency input is missing or unreadable.",
    "Dependency must use an exact version pin.",
    "Dependency version differs from the approved version.",
    "Required SHA-256 hash is missing.",
    "SHA-256 hash has an invalid format.",
    "SHA-256 hash differs from the approved artifact.",
    "Required dependency is missing.",
    "Duplicate dependency detected.",
    "Unexpected dependency detected.",
    "Unsupported requirements syntax or directive.",
    "Required installation protection is missing.",
    "Approved manifest or policy integrity check failed.",
    "Target Python version or platform is unsupported.",
    "Dependency reference files disagree.",
)


class Rejected(Exception):
    def __init__(self, code, line=None):
        self.code = f"HP-VAL-{code:03d}"
        where = f" line {line}" if line else ""
        super().__init__(f"{self.code}{where} {MESSAGES[code - 1]}")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    try:
        return path.read_bytes()
    except OSError:
        raise Rejected(1) from None


def runtime():
    return [sys.implementation.name, *sys.version_info[:2], sysconfig.get_platform()]


def references(policy, manifest, pins):
    if digest(policy) != POLICY_SHA256:
        raise Rejected(12)
    rules = json.loads(policy)
    if runtime() != rules["runtime"]:
        raise Rejected(13)
    if digest(manifest) != rules["manifest_sha256"]:
        raise Rejected(12)
    if digest(pins) != rules["pins_sha256"] or digest(read(DIRECT)) != rules["direct_sha256"]:
        raise Rejected(14)
    data = json.loads(manifest)
    if data["target"] != rules["evaluated"]:
        raise Rejected(14)
    approved = {}
    for item in data["packages"]:
        name, version, wheel = item["name"], item["version"], item["selected"]
        prefix = f"{name.replace('-', '_')}-{version}-"
        if (name in approved or wheel["bytes"] <= 0 or
                not wheel["filename"].startswith(prefix) or
                not wheel["filename"].endswith(".whl") or
                not re.fullmatch("[0-9a-f]{64}", wheel["sha256"])):
            raise Rejected(14)
        approved[name] = (version, wheel["sha256"])
    entries = sorted(f"{n}=={v}" for n, (v, _) in approved.items())
    if len(entries) != rules["packages"] or sorted(pins.decode().splitlines()) != entries:
        raise Rejected(14)
    return approved


def parse(raw, approved):
    # Deliberately smaller grammar than pip. Never forward raw comments or options.
    seen, flags = set(), set()
    for i, line in enumerate(raw.replace(b"\r\n", b"\n").split(b"\n"), 1):
        if not re.fullmatch(rb"[\x20-\x7e]*", line) or b"\\" in line:
            raise Rejected(10, i)
        text = line.decode("ascii").strip()
        if not text or text.startswith("#"):
            continue
        if text in FLAGS:
            if text in flags:
                raise Rejected(10, i)
            flags.add(text)
            continue
        spec, *options = text.split()
        match = re.fullmatch(r"([A-Za-z0-9]+(?:[-._]+[A-Za-z0-9]+)*)([=<>!~].*)?", spec)
        if not match:
            raise Rejected(10, i)
        original, constraint = match.groups()
        name = re.sub(r"[-_.]+", "-", original.lower())
        if name in seen:
            raise Rejected(8, i)
        if name not in approved:
            raise Rejected(9, i)
        if original != name:
            raise Rejected(10, i)
        if not re.fullmatch(r"==[0-9]+(?:\.[0-9]+)*", constraint or ""):
            raise Rejected(2, i)
        version, expected = approved[name]
        if constraint != "==" + version:
            raise Rejected(3, i)
        if not options:
            raise Rejected(4, i)
        if len(options) != 1 or not options[0].startswith("--hash="):
            raise Rejected(10, i)
        if not re.fullmatch("--hash=sha256:[a-f0-9]{64}", options[0]):
            raise Rejected(5, i)
        if options[0] != "--hash=sha256:" + expected:
            raise Rejected(6, i)
        seen.add(name)
    if flags != set(FLAGS):
        raise Rejected(11)
    if seen != set(approved):
        raise Rejected(7)
    records = [f"{n}=={v} --hash=sha256:{h}" for n, (v, h) in sorted(approved.items())]
    return ("\n".join([*FLAGS, *records]) + "\n").encode("ascii")


def validate(candidate=CANDIDATE):
    approved = references(read(POLICY), read(MANIFEST), read(PINS))
    return parse(read(candidate), approved)


def main():
    try:
        snapshot = validate()
    except Rejected as error:
        print(error)
        return 1
    print(f"[PASS] {len(snapshot.splitlines()) - len(FLAGS)} dependency declarations verified")
    return 0


if __name__ == "__main__":
    sys.exit(main())
