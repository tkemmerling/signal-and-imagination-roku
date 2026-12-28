"""Offline helper tests. Never run a real package manager."""
import importlib.util
import json
import io
import contextlib
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("helper", Path(__file__).with_name("install-python.py"))
helper = importlib.util.module_from_spec(spec)
spec.loader.exec_module(helper)
v = helper.validator
pins = dict(line.split("==") for line in v.PINS.read_text().splitlines())
original = v.CANDIDATE.read_bytes()
snapshot = v.validate()


check_environment = helper.check_environment


class InstallTests(unittest.TestCase):
    def setUp(self):
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.before = {"pip": "1"}
        self.after = {**self.before, **pins}
        self.spawn = self.enterContext(patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], 0)))
        self.inspect = self.enterContext(patch.object(helper, "inventory", side_effect=[self.before, self.after]))
        self.environment = self.enterContext(patch.object(helper, "check_environment"))

    def invalid(self, raw, code):
        with patch.object(v, "read", side_effect=self.override(v.CANDIDATE, raw)):
            with self.assertRaises(v.Rejected) as error:
                helper.apply()
        self.assertEqual(error.exception.code, code)
        self.spawn.assert_not_called()

    @staticmethod
    def override(file, data):
        return lambda path: data if path == file else path.read_bytes()

    def test_I01_valid(self):
        helper.apply()
        self.assertEqual(self.spawn.call_count, 2)
        self.assertEqual(self.spawn.call_args.args[0][-1], "check")

    def test_I02_outside_environment(self):
        with patch.object(helper, "ENV", v.ROOT / "absent"), self.assertRaises(helper.Failed):
            check_environment()
        self.spawn.assert_not_called()

    def test_I03_runtime(self):
        with patch.object(v, "runtime", return_value=["cpython", 3, 12, "win32"]):
            self.invalid(original, "HP-VAL-013")

    def test_I04_unpinned(self):
        self.invalid(original.replace(b"requests==", b"requests>="), "HP-VAL-002")

    def test_I05_bad_digest(self):
        digest = original.split(b"sha256:", 1)[1][:64]
        self.invalid(original.replace(digest, b"0" * 64), "HP-VAL-006")

    def test_I06_missing(self):
        raw = b"\n".join(s for s in original.splitlines() if not s.startswith(b"certifi=="))
        self.invalid(raw, "HP-VAL-007")

    def test_I07_snapshot(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "input.txt"
            file.write_bytes(original)
            self.environment.side_effect = lambda: file.write_bytes(b"invalid")

            def consume(args, **kwargs):
                if "install" in args:
                    self.assertEqual(file.read_bytes(), b"invalid")
                    self.assertEqual(Path(args[-1]).read_bytes(), snapshot)
                return subprocess.CompletedProcess(args, 0)

            self.spawn.side_effect = consume
            with patch.object(v, "read", side_effect=lambda p: (file if p == v.CANDIDATE else p).read_bytes()):
                helper.apply()
            self.assertEqual(self.spawn.call_count, 2)

    def test_I08_protections(self):
        helper.apply()
        call = self.spawn.call_args_list[0]
        for flag in ("--only-binary=:all:", "--require-hashes", "--no-deps", "--require-virtualenv", "--isolated"):
            self.assertIn(flag, call.args[0])
        self.assertEqual(call.kwargs["stderr"], subprocess.DEVNULL)

    def test_I09_failure(self):
        self.spawn.return_value = subprocess.CompletedProcess([], 1, stderr="private-fixture")
        with self.assertRaisesRegex(helper.Failed, "^Python installation failed\\.$"):
            helper.apply()
        self.assertEqual(self.spawn.call_count, 1)

    def test_I10_inventory(self):
        for wrong in ({"requests": "0"}, {"unexpected": "1"}):
            self.inspect.side_effect = [self.before, {**self.after, **wrong}]
            with self.assertRaisesRegex(helper.Failed, "inventory"):
                helper.apply()

    def test_I11_consistency(self):
        self.spawn.side_effect = [subprocess.CompletedProcess([], n) for n in (0, 1)]
        with self.assertRaisesRegex(helper.Failed, "consistency"):
            helper.apply()

    def test_I12_cleanup(self):
        for code in (0, 1):
            self.inspect.side_effect = [self.before, self.after]
            self.spawn.reset_mock()
            self.spawn.return_value = subprocess.CompletedProcess([], code)
            self.assertEqual(helper.main(), code)
            path = Path(self.spawn.call_args_list[0].args[0][-1])
            self.assertFalse(path.parent.exists())

    def test_C01_shared_helper(self):
        for name in ("scripts/setup.ps1", "docs/installation.md"):
            self.assertIn("install-python.py", (v.ROOT / name).read_text(encoding="utf8"))

    def test_C02_workflow(self):
        ci = (v.ROOT / ".github/workflows/ci.yml").read_text()
        self.assertLess(ci.index("test-requirements.py"), ci.index("install-python.py"))
        self.assertIn("architecture: x64", ci)
        self.assertNotIn("-r requirements.txt", ci)

    def test_C03_audit(self):
        ci = (v.ROOT / ".github/workflows/ci.yml").read_text()
        self.assertIn(r".\.venv\Scripts\python.exe -I -B -m pip freeze", ci)
        self.assertIn("pip_audit --strict", ci)
        self.assertIn("npm.cmd audit", ci)

    def drift(self, path):
        with patch.object(v, "read", side_effect=self.override(path, path.read_bytes() + b"\n")):
            with self.assertRaises(v.Rejected) as error:
                helper.apply()
        self.assertEqual(error.exception.code, "HP-VAL-014")
        self.spawn.assert_not_called()

    def test_C04_direct(self):
        self.drift(v.DIRECT)

    def test_C05_constraints(self):
        self.drift(v.PINS)
        self.invalid(original.replace(f"requests=={pins['requests']}".encode(), b"requests==0"), "HP-VAL-003")

    def test_C06_override(self):
        tools = v.ROOT / "tools"
        self.assertEqual(json.loads((tools / "package.json").read_bytes())["overrides"]["decode-uri-component"], "0.5.1")
        lock = json.loads((tools / "package-lock.json").read_bytes())["packages"]
        versions = [item["version"] for key, item in lock.items() if key.endswith("/decode-uri-component")]
        self.assertTrue(versions)
        self.assertEqual(set(versions), {"0.5.1"})

    def test_R01_retry(self):
        self.spawn.side_effect = InterruptedError()
        self.assertEqual(helper.main(), 1)
        self.assertFalse(Path(self.spawn.call_args.args[0][-1]).exists())
        self.spawn.side_effect = None
        self.inspect.side_effect = [{**self.before, "requests": pins["requests"]}, self.after]
        helper.apply()

    def test_R02_restore(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "candidate"
            file.write_bytes(b"requests")
            with self.assertRaises(v.Rejected):
                v.validate(file)
            file.write_bytes(original)
            self.assertEqual(v.validate(file), snapshot)

    def test_R03_reuse(self):
        existing = {**self.after, "other": "1"}
        self.inspect.side_effect = [existing, existing.copy()]
        helper.apply()
        self.spawn.assert_called_once()
        self.assertEqual(self.spawn.call_args.args[0][-1], "check")


if __name__ == "__main__":
    unittest.main()
