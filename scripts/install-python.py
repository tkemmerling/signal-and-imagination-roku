"""Install only validated project requirements in the checkout's Windows .venv."""
import importlib.util
from importlib.metadata import distributions
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

spec = importlib.util.spec_from_file_location("validator", Path(__file__).with_name("validate-requirements.py"))
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)
ENV = validator.ROOT / ".venv"


class Failed(Exception):
    """Only fixed, non-sensitive messages may be displayed."""


def check_environment():
    # Under Python 3.12 -S the prefix can still refer to the base interpreter.
    python = ENV / "Scripts/python.exe"
    if (Path(sys.executable).resolve() != python.resolve() or ENV.is_symlink() or ENV.is_junction()
            or not python.is_file()):
        raise Failed("Select the project .venv interpreter.")
    for path in ENV.rglob("*"):
        if path.is_symlink() or path.is_junction() or (path.is_file() and path.stat().st_nlink > 1):
            raise Failed("Linked environment content.")
    cfg = (ENV / "pyvenv.cfg").read_text(encoding="utf8").splitlines()
    settings = [line.strip().lower() for line in cfg if line.lower().strip().startswith("include-system-site-packages")]
    if settings != ["include-system-site-packages = false"]:
        raise Failed("Use an isolated project environment.")


def inventory():
    found = {}
    for dist in distributions(path=[str(ENV / "Lib/site-packages")]):
        if not dist.name or not dist.version:
            raise Failed("Incomplete package metadata.")
        name = re.sub(r"[-_.]+", "-", dist.name.lower())
        if name in found:
            raise Failed("Duplicate package metadata.")
        found[name] = dist.version
    if "pip" not in found:
        raise Failed("Project pip is missing.")
    return found


def pip(*args):
    command = [sys.executable, "-I", "-B", "-m", "pip", "--isolated",
               "--require-virtualenv", "--disable-pip-version-check", *args]
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("PIP_")}
    env["PIP_CONFIG_FILE"] = os.devnull
    result = subprocess.run(command, env=env, stdin=subprocess.DEVNULL,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if result.returncode:
        raise Failed("Python installation failed." if args[0] == "install" else "Python consistency check failed.")


def apply():
    snapshot = validator.validate()
    pins = dict(line.split()[0].split("==") for line in snapshot.decode().splitlines()
                if not line.startswith("--"))
    check_environment()
    before = inventory()
    if any(before[name] != pins[name] for name in pins.keys() & before.keys()):
        raise Failed("Conflicting Python versions.")
    missing = pins.keys() - before.keys()
    if missing:
        # Only the canonical bytes from this invocation may reach pip.
        with tempfile.TemporaryDirectory(prefix="verified-python-") as temp:
            locked = Path(temp) / "requirements.txt"
            locked.write_bytes(snapshot)
            pip("install", "--no-input", "--require-hashes", "--only-binary=:all:",
                "--no-deps", "-r", str(locked))
    pip("check")
    if inventory() != {**before, **pins}:
        raise Failed("Unexpected installed dependency inventory.")
    extras = before.keys() - pins.keys() - {"pip"}
    if extras:
        print(f"[INFO] Retained {len(extras)} unrelated packages.")
    if missing:
        print(f"[PASS] Hash-verified installation for {len(missing)} missing packages.")
    if len(missing) < len(pins):
        print("[INFO] Reused versions checked. Original wheel hashes were not reverified.")


def main():
    try:
        apply()
    except (validator.Rejected, Failed) as error:
        print(f"[FAIL] {error}")
        return 1
    except (OSError, UnicodeError, ValueError):
        print("[FAIL] Check the project environment and temporary directory.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
