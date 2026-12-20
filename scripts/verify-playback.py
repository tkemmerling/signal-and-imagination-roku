"""Verify Signal and Imagination playback and acoustic response on a Windows PC."""

import argparse
import ipaddress
import math
import queue
import re
import statistics
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
from contextlib import contextmanager, nullcontext
from http.client import HTTPConnection, HTTPException


class Roku:
    def __init__(self, address):
        self.address = address

    def request(self, path, post=False):
        connection = HTTPConnection(self.address, 8060, timeout=5)
        try:
            connection.request("POST" if post else "GET", "/" + path)
            response = connection.getresponse()
            if response.status != 200:
                raise RuntimeError(f"{path} returned HTTP {response.status}")
            if not post:
                return ET.fromstring(response.read())
        except (OSError, HTTPException, ET.ParseError):
            raise RuntimeError(f"Cannot read Roku response for {path}") from None
        finally:
            connection.close()

    def preflight(self):
        if self.request("query/device-info").findtext("ecp-setting-mode") != "enabled":
            raise RuntimeError("Enable Roku network access on the private network.")
        name = self.request("query/apps").findtext("app[@id='dev']", "")
        if name.strip() != "Signal and Imagination":
            raise RuntimeError("Signal and Imagination is missing from the developer slot.")
        self.active()

    def active(self):
        if self.request("query/active-app").find("app[@id='dev']") is None:
            raise RuntimeError("Developer channel is not active.")

    def key(self, key):
        self.active()
        self.request("keypress/" + key, post=True)

    def muted(self):
        audio = self.request("query/audio-device")
        values = [audio.findtext(".//global/muted"),
                  audio.findtext(".//destination[@name='speakers']/muted")]
        if values[0] not in ("true", "false") or values[0] != values[1]:
            raise RuntimeError("Cannot confirm matching global and speaker mute states.")
        return values[0] == "true"

    def set_mute(self, target):
        if self.muted() != target:
            self.key("VolumeMute")
            time.sleep(1)
            if self.muted() != target:
                raise RuntimeError("Mute change unconfirmed.")

    def position(self):
        player = self.request("query/media-player")
        if player.get("state") != "play":
            return None
        match = re.fullmatch(r"(\d+)\s*ms", player.findtext("position", "").strip())
        if not match:
            raise RuntimeError("Missing player position in milliseconds.")
        return int(match[1]) / 1000


@contextmanager
def microphone(name):
    # Keep one DirectShow stream open. Drain levels even during network calls.
    filters = ("aformat=sample_fmts=flt:sample_rates=16000:channel_layouts=mono,"
               "asetnsamples=n=16000,astats=metadata=1:reset=1,"
               "ametadata=print:key=lavfi.astats.Overall.RMS_level")
    command = ["ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-f", "dshow",
               "-audio_buffer_size", "100", "-i", "audio=" + name,
               "-af", filters, "-f", "null", "NUL"]
    levels = queue.Queue()
    with subprocess.Popen(command, stderr=subprocess.PIPE, stdout=subprocess.DEVNULL) as proc:
        def drain():
            for line in proc.stderr:
                if b"RMS_level=" in line:
                    levels.put((time.monotonic(), float(line.split(b"RMS_level=")[1])))
            levels.put(None)

        thread = threading.Thread(target=drain, daemon=True)
        thread.start()

        def read_after(cutoff):
            while True:
                try:
                    sample = levels.get(timeout=10)
                except queue.Empty:
                    sample = None
                if sample is None:
                    raise RuntimeError("No microphone levels. Check FFmpeg, device name and permissions.")
                if sample[0] >= cutoff:
                    return sample[1]

        try:
            read_after(0)
            yield read_after
        finally:
            proc.kill()
            thread.join(timeout=2)


def start(tv, mode):
    position = tv.position()
    if mode == "playing":
        if position is None:
            raise RuntimeError("Start playback first or choose another start mode.")
        return position
    if position is not None:
        raise RuntimeError("Already playing. Use --start playing.")
    tv.key("Play" if mode == "poster" else "Select")
    for _ in range(20):
        time.sleep(1)
        position = tv.position()
        if position is not None:
            return position
    raise RuntimeError("Playback did not start. Inspect the screen for a Resume prompt or error.")


def advance(tv, previous):
    tv.active()
    position = tv.position()
    if position is None or position <= previous:
        raise RuntimeError("Playback stopped or position failed to advance.")
    return position


def measure(tv, read, position):
    medians = []
    for muted in (True, False, True, False, True):
        tv.set_mute(muted)
        # Ignore queued samples, the transition and microphone gain settling.
        cutoff = time.monotonic() + 4
        samples = [read(cutoff) for _ in range(5)]
        if not all(map(math.isfinite, samples)):
            raise RuntimeError("Invalid or silent microphone input.")
        position = advance(tv, position)
        if tv.muted() != muted:
            raise RuntimeError("TV mute changed during measurement.")
        medians.append(statistics.median(samples))
        print(f"{position:7.1f} s  {'muted' if muted else 'unmuted':8} "
              f"{medians[-1]:6.1f} dBFS", flush=True)
    return medians


def verify(tv, args):
    tv.preflight()
    if args.video_only:
        print("Video only. Audio skipped.", flush=True)
    else:
        original = tv.muted()
        print(f"Original mute = {original}", flush=True)
    with (nullcontext() if args.video_only else microphone(args.mic)) as read:
        first = start(tv, args.start)
        try:
            time.sleep(3)
            second = advance(tv, first)
            print(f"Playback advanced from {first:.1f} to {second:.1f} s", flush=True)
            if args.video_only:
                for _ in range(2):
                    time.sleep(3)
                    second = advance(tv, second)
                    print(f"Playback advanced to {second:.1f} s", flush=True)
            else:
                levels = measure(tv, read, second)
        finally:
            if not args.video_only:
                try:
                    tv.set_mute(original)
                    print(f"Restored mute = {original}")
                except BaseException:
                    print(f"WARNING: Check TV manually. Original mute = {original}", file=sys.stderr)
                    raise
            if args.start != "playing" and tv.position() is not None:
                tv.key("Back")
                time.sleep(2)
                if tv.position() is not None:
                    raise RuntimeError("Playback still active after Back.")

    if args.video_only:
        print("Playback PASS. Audio skipped.")
        return 0
    gains = [levels[i] - max(levels[i-1], levels[i+1]) for i in (1, 3)]
    print(f"Playback PASS. Sound increases {gains[0]:+.1f}, {gains[1]:+.1f} dB")
    if min(gains) < args.min_db:
        print("Audio INCONCLUSIVE. Try a louder scene in a quiet room.")
        return 2
    print("Audio PASS. Both mute cycles showed the expected acoustic change.")
    return 0


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("roku", type=ipaddress.IPv4Address)
    parser.add_argument("--start", choices=["poster", "resume", "playing"], required=True,
                        help="Confirm the current screen. Sends Play, Select or no start key.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--video-only", action="store_true", help="Skip audio controls (default).")
    mode.add_argument("--audio", action="store_true", help="Sample the microphone and toggle TV mute.")
    parser.add_argument("--mic", help="DirectShow input name, required with --audio.")
    parser.add_argument("--min-db", type=float, default=6.0)
    args = parser.parse_args(argv)
    if args.audio and not (args.mic or "").strip():
        parser.error("--audio requires --mic with a DirectShow input name")
    if args.mic and not args.audio:
        parser.error("--mic requires --audio")
    args.video_only = not args.audio
    if not 0 < args.min_db < math.inf:
        parser.error("--min-db must be positive and finite")
    return args


def main():
    args = parse_args()
    try:
        return verify(Roku(str(args.roku)), args)
    except (RuntimeError, OSError, KeyboardInterrupt) as error:
        check = "playback" if args.video_only else "playback and mute"
        print(f"Stopped: {error or 'interrupted'}. Check {check} on TV.", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
