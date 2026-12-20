import getpass
import ipaddress
import hashlib
import io
import json
import os
from pathlib import Path
import re
import socket
import sys
import time
from zipfile import ZipFile, ZIP_DEFLATED

import requests
from settings import installed_endpoint, settings, validate_endpoint
from requests.auth import HTTPDigestAuth


ROOT = Path(__file__).resolve().parents[1]
ARCHIVE_NAME = "signal-and-imagination.zip"


def verify_api(endpoint, token):
    auth = {"Authorization": f"Bearer {token}"}
    anonymous = requests.get(f"{endpoint}/movies", timeout=15, allow_redirects=False)
    invalid = requests.post(f"{endpoint}/play", headers=auth, json={"key": "../example.mp4"}, timeout=15, allow_redirects=False)
    catalog = requests.get(f"{endpoint}/movies", headers=auth, timeout=15, allow_redirects=False)
    if (anonymous.status_code, invalid.status_code, catalog.status_code) != (401, 400, 200):
        raise RuntimeError(f"Movie API check failed ({anonymous.status_code}, {invalid.status_code}, {catalog.status_code}).")

    page = catalog.json()
    if not page["movies"]:
        raise RuntimeError("The first catalog page contains no videos to verify.")
    first_movie = page["movies"][0]["key"]
    time.sleep(1)
    play = requests.post(f"{endpoint}/play", headers=auth, json={"key": first_movie}, timeout=15, allow_redirects=False)
    if play.status_code != 200:
        raise RuntimeError(f"The movie API could not sign a playback link (HTTP {play.status_code}).")
    with requests.get(play.json()["url"], headers={"Range": "bytes=0-63"}, stream=True, timeout=15, allow_redirects=False) as media:
        if media.status_code != 206:
            raise RuntimeError(f"The movie playback link could not serve a byte range (HTTP {media.status_code}).")
    total = len(page["movies"])
    if page["next"]:
        next_page = requests.get(f"{endpoint}/movies", headers=auth, params={"cursor": page["next"]}, timeout=15, allow_redirects=False)
        if next_page.status_code != 200 or next_page.json()["movies"] == page["movies"]:
            raise RuntimeError("The movie API did not return the next catalog page.")
        total += len(next_page.json()["movies"])
    print(f"API verified: anonymous access denied, invalid key rejected, {total} video entries checked, and signed S3 range returned HTTP 206.", flush=True)


def package_files(mode="off"):
    names = (ROOT / "scripts/package-files.txt").read_text(encoding="utf-8").splitlines()
    required = {"manifest", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"}
    allowed = r"source/[\w-]+\.brs|components/[\w-]+\.(?:brs|xml)|images/[\w-]+\.(?:png|jpg)"
    if (len(names) != len(set(names)) or not required.issubset(names)
            or any(not re.fullmatch(allowed, name) for name in set(names) - required)):
        raise RuntimeError("Invalid entry in scripts/package-files.txt.")
    if "images/tmdb.png" in names:
        raise RuntimeError("The attribution mark must stay outside the base package list.")
    if mode == "tmdb":
        names.append("images/tmdb.png")
    missing = []
    for name in names:
        path = ROOT / name
        if not path.is_file() or path.resolve() != path:
            missing.append(name)
    if missing:
        raise RuntimeError("Missing or linked package files. Supply approved assets first: " + ", ".join(missing))
    return names


def build_package(endpoint, token):
    cfg = settings()
    mode = cfg.get("metadata", "off")
    validate_endpoint(endpoint, cfg["region"])
    buffer = io.BytesIO()
    with ZipFile(buffer, "w", ZIP_DEFLATED) as package:
        for name in package_files(mode):
            package.write(ROOT / name, name)
        levels = ROOT / ".local/owned/backdrop-levels.json"
        package.writestr("config/backdrop-levels.json", levels.read_bytes() if mode == "owned" and levels.exists() else b"{}")
        package.writestr("config/device.json", json.dumps({"endpoint": endpoint, "token": token, "metadata": mode}))
    return buffer.getvalue()


def installer_state(result):
    match = re.search(r"JSON\.parse\('([^'\r\n]+)'\)", result.text)
    if result.status_code != 200 or not match:
        raise RuntimeError(f"Could not read the Roku installer (HTTP {result.status_code}).")
    return json.loads(match.group(1))


def sideload(address, password, package):
    roku = requests.Session()
    roku.trust_env = False
    roku.auth = HTTPDigestAuth("rokudev", password)
    installer = f"http://{address}/plugin_install"
    state = installer_state(roku.get(installer, timeout=10, allow_redirects=False))
    installed = state["packages"]
    if any(app.get("archiveFileName") != ARCHIVE_NAME for app in installed):
        raise RuntimeError("The Roku has another sideloaded app. Upload skipped.")

    digest = hashlib.md5(package).hexdigest()
    if any(app["md5"] == digest for app in installed):
        print("This Roku package is already installed.", flush=True)
        return

    console = socket.create_connection((address, 8085), timeout=5)
    with console:
        uploaded = installer_state(roku.post(installer, data={"mysubmit": "Install"}, files={
            "archive": (ARCHIVE_NAME, package, "application/zip")
        }, timeout=25, allow_redirects=False))
        if not any(message.get("text") == "Install Success." for message in uploaded.get("messages") or []):
            raise RuntimeError("Roku did not report a successful install.")
        verified = installer_state(roku.get(installer, timeout=10, allow_redirects=False))
        if not any(app["md5"] == digest for app in verified["packages"]):
            raise RuntimeError("The installed package checksum does not match.")
        print("Roku installation verified.", flush=True)

        console.settimeout(2)
        deadline = time.monotonic() + 20
        output = b""
        while time.monotonic() < deadline:
            try:
                chunk = console.recv(16384)
            except TimeoutError:
                continue
            if not chunk:
                break
            output += chunk
            if b"Signal and Imagination home ready." in output:
                print("The Roku opened the Signal and Imagination home screen.", flush=True)
                return
            loaded = re.search(rb"Movie catalog loaded:\s*(\d+)", output)
            if loaded:
                print(f"The Roku loaded {loaded.group(1).decode()} movies from the authenticated API.", flush=True)
                return
            if b"Signal and Imagination PIN setup required." in output:
                print("The Roku is asking you to create your PIN.", flush=True)
                return
            if b"Signal and Imagination PIN unlock required." in output:
                print("The Roku is waiting for your PIN before loading movies.", flush=True)
                return
            if b"Syntax Error" in output or b"runtime error" in output.lower():
                lines = [line for line in output.splitlines() if re.search(rb"(?:runtime error|Syntax Error|\.brs\(\d+\))", line, re.I)]
                for line in lines[:5]:
                    if b"http" not in line.lower() and b"token" not in line.lower():
                        print(line.decode("utf-8", errors="replace"), flush=True)
                raise RuntimeError("The Roku reported a channel error.")
        raise RuntimeError("The channel was installed, but the Roku did not report that it loaded the PIN screen or the catalog.")


def main():
    if len(sys.argv) != 2:
        raise RuntimeError("Supply the Roku private IPv4 address or --check-api.")
    if sys.argv[1] != "--check-api":
        try:
            address = ipaddress.IPv4Address(sys.argv[1])
        except ValueError:
            raise RuntimeError("Expected a private Roku IPv4 address.") from None
        if not any(address in ipaddress.ip_network(net) for net in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")):
            raise RuntimeError("Use the Roku address on your private network.")
        package_files(settings().get("metadata", "off"))
    endpoint = installed_endpoint(settings())
    token = os.environ.pop("ROKU_MOVIES_TOKEN", "")
    if not token.strip():
        raise RuntimeError("Missing device token. Run scripts/sideload.ps1.")
    verify_api(endpoint, token)
    if sys.argv[1:] == ["--check-api"]:
        return
    address = sys.argv[1]
    password = os.environ.pop("ROKU_INSTALLER_PASSWORD", None) or getpass.getpass("Roku developer password: ")
    sideload(address, password, build_package(endpoint, token))


if __name__ == "__main__":
    try:
        main()
    except requests.RequestException as error:
        sys.exit(f"Network check failed ({type(error).__name__}).")
    except RuntimeError as error:
        sys.exit(str(error))
