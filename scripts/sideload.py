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
from package_files import package_files as validate_package_files
from settings import installed_endpoint, settings, validate_endpoint
from requests.auth import HTTPDigestAuth


ROOT = Path(__file__).resolve().parents[1]
ARCHIVE_NAME = "signal-and-imagination.zip"


class OperatorError(RuntimeError):
    """Safe to display. Never include external messages or response bodies."""


def check_console(output):
    # A line containing an error can also contain media names or credentials.
    if b"syntax error" in output.lower():
        message = "[ERROR] ROKU101 Channel compilation failed."
    elif b"runtime error" in output.lower():
        message = "[ERROR] ROKU102 Channel runtime error detected."
    else:
        return

    sources = {name for name in package_files() if name.endswith(".brs")}
    for match in re.finditer(rb"pkg:/((?:components|source)/[A-Za-z0-9_-]+\.brs)\(([1-9][0-9]{0,4})\)", output):
        name, line = (part.decode("ascii") for part in match.groups())
        if name in sources:
            message += f" See {name}({line})."
            break
    raise OperatorError(message + " Check the source and run the offline checks.")


def verify_api(endpoint, token):
    auth = {"Authorization": f"Bearer {token}"}
    anonymous = requests.get(f"{endpoint}/movies", timeout=15, allow_redirects=False)
    invalid = requests.post(f"{endpoint}/play", headers=auth, json={"key": "../example.mp4"}, timeout=15, allow_redirects=False)
    catalog = requests.get(f"{endpoint}/movies", headers=auth, timeout=15, allow_redirects=False)
    if (anonymous.status_code, invalid.status_code, catalog.status_code) != (401, 400, 200):
        raise OperatorError(f"Movie API check failed ({anonymous.status_code}, {invalid.status_code}, {catalog.status_code}).")

    page = catalog.json()
    if not page["movies"]:
        raise OperatorError("The first catalog page contains no videos to verify.")
    first_movie = page["movies"][0]["key"]
    time.sleep(1)
    play = requests.post(f"{endpoint}/play", headers=auth, json={"key": first_movie}, timeout=15, allow_redirects=False)
    if play.status_code != 200:
        raise OperatorError(f"The movie API could not sign a playback link (HTTP {play.status_code}).")
    with requests.get(play.json()["url"], headers={"Range": "bytes=0-63"}, stream=True, timeout=15, allow_redirects=False) as media:
        if media.status_code != 206:
            raise OperatorError(f"The movie playback link could not serve a byte range (HTTP {media.status_code}).")
    total = len(page["movies"])
    if page["next"]:
        next_page = requests.get(f"{endpoint}/movies", headers=auth, params={"cursor": page["next"]}, timeout=15, allow_redirects=False)
        if next_page.status_code != 200 or next_page.json()["movies"] == page["movies"]:
            raise OperatorError("The movie API did not return the next catalog page.")
        total += len(next_page.json()["movies"])
    print(f"API verified: anonymous access denied, invalid key rejected, {total} video entries checked, and signed S3 range returned HTTP 206.", flush=True)


def package_files(mode="off"):
    return validate_package_files(ROOT, mode)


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
        raise OperatorError(f"Could not read the Roku installer (HTTP {result.status_code}).")
    return json.loads(match.group(1))


def sideload(address, password, package):
    roku = requests.Session()
    roku.trust_env = False
    roku.auth = HTTPDigestAuth("rokudev", password)
    installer = f"http://{address}/plugin_install"
    state = installer_state(roku.get(installer, timeout=10, allow_redirects=False))
    installed = state["packages"]
    if any(app.get("archiveFileName") != ARCHIVE_NAME for app in installed):
        raise OperatorError("The Roku has another sideloaded app. Upload skipped.")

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
            raise OperatorError("Roku did not report a successful install.")
        verified = installer_state(roku.get(installer, timeout=10, allow_redirects=False))
        if not any(app["md5"] == digest for app in verified["packages"]):
            raise OperatorError("The installed package checksum does not match.")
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
            check_console(output)
            if b"Signal and Imagination home ready." in output:
                print("The Roku opened the Signal and Imagination home screen.", flush=True)
                return
            loaded = re.search(rb"Movie catalog loaded:\s*\d+", output)
            if loaded:
                print("The Roku loaded the movie catalog.", flush=True)
                return
            if b"Signal and Imagination PIN setup required." in output:
                print("The Roku is asking you to create your PIN.", flush=True)
                return
            if b"Signal and Imagination PIN unlock required." in output:
                print("The Roku is waiting for your PIN before loading movies.", flush=True)
                return
        raise OperatorError("[ERROR] ROKU103 Startup unconfirmed. Check the TV and installed build before retrying.")


def main():
    if len(sys.argv) != 2:
        raise OperatorError("Supply the Roku private IPv4 address or --check-api.")
    if sys.argv[1] != "--check-api":
        try:
            address = ipaddress.IPv4Address(sys.argv[1])
        except ValueError:
            raise OperatorError("Expected a private Roku IPv4 address.") from None
        if not any(address in ipaddress.ip_network(net) for net in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")):
            raise OperatorError("Use the Roku address on your private network.")
        package_files(settings().get("metadata", "off"))
    endpoint = installed_endpoint(settings())
    token = os.environ.pop("ROKU_MOVIES_TOKEN", "")
    if not token.strip():
        raise OperatorError("Missing device token. Run scripts/sideload.ps1.")
    verify_api(endpoint, token)
    if sys.argv[1:] == ["--check-api"]:
        return
    address = sys.argv[1]
    password = os.environ.pop("ROKU_INSTALLER_PASSWORD", None) or getpass.getpass("Roku developer password: ")
    sideload(address, password, build_package(endpoint, token))


def cli():
    try:
        main()
    except OperatorError as error:
        raise SystemExit(str(error)) from None
    except requests.RequestException:
        raise SystemExit("Network check failed. Verify connectivity and installed state before retrying.") from None
    except Exception:
        # Last-resort CLI boundary. Third-party exceptions may include private data.
        raise SystemExit("Channel check failed. Check package inputs, API responses and installed state privately.") from None


if __name__ == "__main__":
    cli()
