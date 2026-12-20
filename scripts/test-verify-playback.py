"""Offline checks. No network, microphone or Roku required."""

import io
import runpy
import unittest
from contextlib import redirect_stderr, nullcontext, redirect_stdout
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
from xml.etree.ElementTree import fromstring

script = runpy.run_path(str(Path(__file__).with_name("verify-playback.py")))
verify = script["verify"]


class FakeTV(script["Roku"]):
    def __init__(self):
        self.mute = True
        self.playing = False
        self.active_id = "dev"
        self.keys = []
        self.elapsed = 0

    def request(self, path, post=False):
        if post:
            key = path.split("/")[1]
            self.keys.append(key)
            if key == "VolumeMute":
                self.mute = not self.mute
            else:
                self.playing = key != "Back"
            return
        self.elapsed += 1000
        state = "play" if self.playing else "close"
        muted = f"<muted>{str(self.mute).lower()}</muted>"
        return fromstring({
            "query/device-info": "<info><ecp-setting-mode>enabled</ecp-setting-mode></info>",
            "query/apps": "<apps><app id='dev'>Signal and Imagination</app></apps>",
            "query/active-app": f"<active><app id='{self.active_id}'/></active>",
            "query/audio-device": (f"<audio><global>{muted}</global>"
                                   "<destination name='spdif'><muted>false</muted></destination>"
                                   f"<destination name='speakers'>{muted}</destination></audio>"),
            "query/media-player": f"<player state='{state}'><position>{self.elapsed} ms</position></player>",
        }[path])


class PlaybackTest(unittest.TestCase):
    def setUp(self):
        self.tv = FakeTV()

    def check(self, levels, mode="poster"):
        args = SimpleNamespace(start=mode, mic="offline", min_db=6, video_only=False)
        samples = iter(value for level in levels for value in [level] * 5)

        def read(_):
            value = next(samples)
            if isinstance(value, BaseException):
                raise value
            return value

        with patch.dict(verify.__globals__, microphone=lambda _: nullcontext(read)):
            with patch("time.sleep"), redirect_stdout(io.StringIO()):
                return verify(self.tv, args)

    def video(self, mode):
        with patch.object(self.tv, "muted", side_effect=AssertionError("TV audio accessed")):
            with patch("subprocess.Popen", side_effect=AssertionError("FFmpeg launched")):
                with patch("time.sleep"), redirect_stdout(io.StringIO()) as output:
                    result = verify(self.tv, SimpleNamespace(start=mode, video_only=True))
                self.assertIn("Playback PASS. Audio skipped.", output.getvalue())
                self.assertEqual(result, 0)

    def test_other_channel_stops_before_keys(self):
        apps = fromstring("<apps><app id='dev'>Other Channel</app></apps>")
        with patch.object(self.tv, "request", side_effect=[fromstring(
                "<info><ecp-setting-mode>enabled</ecp-setting-mode></info>"), apps]):
            with self.assertRaisesRegex(RuntimeError, "developer slot"):
                self.tv.preflight()
        self.assertFalse(self.tv.keys)

    def test_audio_is_opt_in(self):
        parse = script["parse_args"]
        command = ["192.0.2.1", "--start", "poster"]
        self.assertTrue(parse(command).video_only)
        self.assertTrue(parse(command + ["--video-only"]).video_only)
        self.assertFalse(parse(command + ["--audio", "--mic", "test"]).video_only)
        for extra in (["--audio"], ["--mic", "test"], ["--audio", "--video-only"]):
            with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                parse(command + extra)

    def test_video_starts_and_exits(self):
        for mode, key in (("poster", "Play"), ("resume", "Select")):
            self.tv.keys.clear()
            self.video(mode)
            self.assertEqual(self.tv.keys, [key, "Back"])

    def test_video_already_playing(self):
        with patch.object(self.tv, "position", side_effect=[1, 4, 7, 10]) as positions:
            self.video("playing")
            self.assertEqual(positions.call_count, 4)
        self.assertFalse(self.tv.keys)

    def test_video_late_stall(self):
        with patch.object(self.tv, "position", side_effect=[1, 4, 7, 7]):
            with self.assertRaisesRegex(RuntimeError, "advance"):
                self.video("playing")

    def test_observed_levels(self):
        self.assertEqual(self.check([-91.2, -76.4, -92.8, -81.8, -94.4]), 0)
        self.assertEqual(self.tv.keys, ["Play"] + ["VolumeMute"] * 4 + ["Back"])
        self.assertTrue(self.tv.mute)

    def test_one_weak_cycle(self):
        self.tv.playing = True
        self.tv.mute = False
        self.assertEqual(self.check([-90, -80, -90, -81, -83], "playing"), 2)
        self.assertFalse(self.tv.mute)
        self.assertTrue(self.tv.playing)

    def test_interrupt_restores_mute(self):
        with self.assertRaises(KeyboardInterrupt):
            self.check([-90, KeyboardInterrupt()], "resume")
        self.assertEqual(self.tv.keys, ["Select", "VolumeMute", "VolumeMute", "Back"])

    def test_inactive(self):
        self.tv.active_id = "home"
        with self.assertRaisesRegex(RuntimeError, "not active"):
            self.check([])
        self.assertFalse(self.tv.keys)

    def test_stalled(self):
        with patch.object(self.tv, "position", return_value=10), self.assertRaisesRegex(RuntimeError, "advance"):
            self.check([], "playing")
        self.assertFalse(self.tv.keys)

    def test_microphone_failure(self):
        with self.assertRaisesRegex(RuntimeError, "microphone"):
            self.check([-90, float("-inf")])
        self.assertTrue(self.tv.mute)


if __name__ == "__main__":
    unittest.main()
