"""Offline validation and wrapper checks using synthetic targets only."""
from contextlib import redirect_stderr
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from config_validation import EXAMPLE, load_config

HERE = Path(__file__).resolve().parent
TARGET = dict(account="012345678901", bucket="private-fixture", region="us-west-2", stack="FixtureStack")


class ConfigTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="config test ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.local = self.root / ".local"
        self.local.mkdir()
        self.path = self.local / "config.json"

    def reject(self, code, raw=None):
        if raw is not None:
            self.path.write_bytes(raw if isinstance(raw, bytes) else raw.encode())
        with self.assertRaises(SystemExit) as caught:
            load_config(self.path)
        message = str(caught.exception)
        self.assertIn(code, message)
        for secret in (*TARGET.values(), "secret-key", str(self.root), "Traceback"):
            self.assertNotIn(secret, message)
        return message

    def test_file_errors(self):
        self.reject("CFG001")
        with patch.object(Path, "read_text", side_effect=PermissionError("secret-key")):
            self.reject("CFG002")
        self.reject("CFG003", " \t\n")
        self.reject("CFG007", b"\xff")
        self.assertIn("line 2, column", self.reject("CFG004", '{\n"secret-key": }'))
        for bad in ('{"x": NaN}', "Infinity", "[" * 2000):
            self.reject("CFG004", bad)
        for root in ("[]", "null", "false", "123", '"secret-key"'):
            self.reject("CFG005", root)

    def test_duplicate_and_unknown_keys(self):
        for key in (*TARGET, "metadata", "secret-key"):
            with self.subTest(key=key):
                raw = json.dumps(dict(TARGET, metadata="off"))[:-1]
                if key == "secret-key":
                    raw += ', "secret-key": 1'
                self.reject("CFG006", raw + f', "{key}": "private-fixture"}}')
        self.reject("CFG006", r'{"account":1,"\u0061ccount":2}')
        self.reject("CFG008", json.dumps(dict(TARGET, Account="secret-key")))
        self.reject("CFG008", json.dumps(dict(TARGET, extra={"secret-key": 1})))

    def test_missing_and_invalid_fields_together(self):
        for raw in ("{}", (HERE.parent / "config.example.json").read_text()):
            message = self.reject("CFG101", raw)
            for code in ("CFG103", "CFG105", "CFG107"):
                self.assertIn(code, message)
        message = self.reject("CFG102", json.dumps(dict(account=1, region="US", bucket="_",
                                                       stack="0", metadata="Owned")))
        self.assertIn("5 configuration errors found.", message)
        for code in ("CFG104", "CFG106", "CFG108", "CFG109"):
            self.assertIn(code, message)

    def test_field_boundaries(self):
        cases = {
            "account": ("CFG102", ["1" * 11, "1" * 13, "１" * 12, 123456789012]),
            "region": ("CFG104", ["US-east-1", "us-EAST-1", "us-east"]),
            "bucket": ("CFG106", ["ab", "a" * 64, "-ab", "ab-", "a.b", "s3://private-fixture"]),
            "stack": ("CFG108", ["a" * 65, "0abc", "a_b"]),
            "metadata": ("CFG109", ["", "TMDB", "automatic"]),
        }
        for key, (code, invalid) in cases.items():
            for value in invalid + [None, False, [], {}]:
                with self.subTest(key=key, value=value):
                    self.reject(code, json.dumps({**TARGET, key: value}))
            self.reject("CFG110", json.dumps({**TARGET, key: " private-fixture "}))
        for bucket, stack in (("abc", "A"), ("a" * 63, "A" * 64)):
            cfg = dict(TARGET, bucket=bucket, stack=stack)
            self.path.write_text(json.dumps(cfg))
            self.assertEqual(load_config(self.path), cfg)

    def test_modes_bom_and_legacy(self):
        for mode in (None, "off", "tmdb", "owned"):
            cfg = dict(TARGET, metadata=mode) if mode else TARGET
            self.path.write_text(json.dumps(cfg), encoding="utf-8-sig")
            self.assertEqual(load_config(self.path), cfg)

    def test_placeholders_and_warning(self):
        self.reject("CFG203", json.dumps(dict(EXAMPLE, metadata="off")))
        for key, value in (("account", EXAMPLE["account"]), ("account", "YOUR_ACCOUNT_ID"),
                           ("bucket", "YOUR_BUCKET_NAME"), ("stack", "REPLACE_ME")):
            self.reject("CFG201", json.dumps({**TARGET, key: value}))
        cfg = dict(EXAMPLE, account=TARGET["account"])
        self.path.write_text(json.dumps(cfg))
        with redirect_stderr(io.StringIO()) as stream:
            self.assertEqual(load_config(self.path), cfg)
        self.assertIn("CFG202", stream.getvalue())
        self.assertNotIn(cfg["bucket"], stream.getvalue())

    def wrapper(self, script, *args, status=1, private=False):
        scripts = self.root / "scripts"
        scripts.mkdir(exist_ok=True)
        for name in ("config_validation.py", script):
            shutil.copyfile(HERE / name, scripts / name)
        # No live implementation, service credentials or installation target in this checkout.
        def snapshot():
            return {p.name: (p.read_bytes(), p.stat().st_mtime_ns) for p in self.local.iterdir()}

        before = snapshot()
        result = subprocess.run([shutil.which("pwsh"), "-NoProfile", "-File", scripts / script, *args],
                                cwd=self.root, capture_output=True, text=True, timeout=30)
        self.assertEqual(snapshot(), before)
        output = result.stdout + result.stderr
        self.assertNotIn(str(self.root), output)
        self.assertNotIn("secret-key", output)
        if not private:
            for value in TARGET.values():
                self.assertNotIn(value, output)
        self.assertEqual(result.returncode, status, output)
        return output

    def test_validation_precedes_tokens(self):
        self.path.write_text('{"metadata":"off","metadata":"owned","secret-key":"private-fixture"}')
        for name, args in (("deploy-api.ps1", ["-Apply", "-InitializeToken"]),
                           ("sideload.ps1", ["-Target", "fixture"]),
                           ("sideload.ps1", ["-Target", "--check-api"]),
                           ("cache-tmdb.ps1", [])):
            with self.subTest(script=name, args=args):
                self.assertIn("CFG006", self.wrapper(name, *args))
        self.path.write_text(json.dumps(TARGET))
        self.assertIn("without -Apply", self.wrapper("deploy-api.ps1", "-ShowTarget", "-Apply"))

    def test_mode_guard_before_import(self):
        self.path.write_text(json.dumps(TARGET))
        # The disabled importer must stop before trying to decrypt this synthetic file.
        (self.local / "tmdb.dpapi").write_text("secret-key")
        self.assertIn("TMDB import is disabled", self.wrapper("cache-tmdb.ps1"))

    def test_private_preview_is_explicit(self):
        self.assertIn("CFG001", self.wrapper("deploy-api.ps1"))
        self.path.write_text(json.dumps(TARGET))
        output = self.wrapper("deploy-api.ps1", status=0)
        self.assertIn("Defaulting to off", output)
        self.assertIn("hidden", output)
        output = self.wrapper("deploy-api.ps1", "-ShowTarget", status=0, private=True)
        for value in TARGET.values():
            self.assertIn(value, output)
        self.path.write_text('{"secret-key": "private-fixture"}')
        self.assertIn("CFG008", self.wrapper("deploy-api.ps1", "-ShowTarget"))


if __name__ == "__main__":
    unittest.main()
