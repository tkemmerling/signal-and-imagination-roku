"""36 offline cases. All mutations use in-memory copies."""
import contextlib
import importlib.util
import io
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("validator", Path(__file__).with_name("validate-requirements.py"))
v = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v)
raw = v.read(v.CANDIDATE)
policy, manifest, pins = map(v.read, (v.POLICY, v.MANIFEST, v.PINS))
approved = v.references(policy, manifest, pins)
rows = raw.decode().splitlines()
req = next(r for r in rows if r.startswith("requests=="))
pin, option = req.split()
sha = option.split(":")[1]
other = approved["certifi"][1]
baseline = v.validate()


def change(value):
    return raw.replace(req.encode(), value.encode())


def drop(name):
    return "\n".join(r for r in rows if not r.startswith(name + "==")).encode()


class Cases(unittest.TestCase):
    def reject(self, number, func, *args):
        with self.assertRaises(v.Rejected) as err:
            func(*args)
        self.assertEqual(err.exception.code, f"HP-VAL-{number:03d}")
        self.assertNotIn("PRIVATE", str(err.exception))

    def bad(self, code, data):
        self.reject(code, v.parse, data, approved)

    def test_V01(self):
        self.assertEqual(len(approved), 11)
        self.assertEqual(set(baseline.splitlines()), {s.encode() for s in rows if s and not s.startswith("#")})
        self.assertEqual(v.parse(baseline, approved), baseline)

    def test_V02(self):
        self.assertEqual(v.parse("\n".join(rows[:3] + rows[:2:-1]).encode(), approved), baseline)

    def test_V03(self):
        self.assertEqual(v.parse(b"\n  \n" + raw, approved), baseline)

    def test_V04(self):
        self.assertEqual(v.parse(b"# PRIVATE\n" + raw, approved), baseline)

    def test_V05(self):
        self.assertEqual(v.parse(b"\r\n".join(raw.splitlines()), approved), baseline)

    def test_V06(self):
        self.assertEqual(v.parse(b"\n".join(raw.splitlines()), approved), baseline)

    def test_V07(self):
        self.bad(2, change(req.replace("==", ">=")))

    def test_V08(self):
        self.bad(2, change("requests " + option))

    def test_V09(self):
        self.bad(2, change(req.replace("==", "~=")))

    def test_V10(self):
        self.bad(2, change("requests==2.* " + option))

    def test_V11(self):
        self.bad(2, change(req.replace("==", "!=")))

    def test_V12(self):
        self.bad(3, change("requests==0 " + option))

    def test_V13(self):
        self.bad(2, change("requests>=2.34.2,<3 " + option))

    def test_V14(self):
        self.bad(2, change(req.replace("==", "===")))

    def test_V15(self):
        self.bad(4, change(pin))

    def test_V16(self):
        self.bad(6, change(req.replace(sha, "0" * 64)))

    def test_V17(self):
        self.bad(5, change(req[:-1]))

    def test_V18(self):
        self.bad(5, change(req[:-1] + "g"))

    def test_V19(self):
        self.bad(5, change(req.replace("sha256", "sha512")))

    def test_V20(self):
        self.bad(10, change(req + " --hash=sha256:" + other))

    def test_V21(self):
        self.bad(6, change(req.replace(sha, other)))

    def test_V22(self):
        altered = manifest.replace(sha.encode(), other.encode())
        self.reject(12, v.references, policy, altered, pins)
        altered_policy = policy.replace(v.digest(manifest).encode(), v.digest(altered).encode())
        self.reject(12, v.references, altered_policy, altered, pins)

    def test_V23(self):
        self.bad(7, drop("requests"))

    def test_V24(self):
        self.bad(7, drop("certifi"))

    def test_V25(self):
        self.bad(8, raw + b"\n" + req.encode())

    def test_V26(self):
        self.bad(8, raw + b"\nCharset_Normalizer==3.5.3 " + option.encode())

    def test_V27(self):
        self.bad(9, change("unexpected==1 " + option))

    def test_V28(self):
        self.reject(14, v.references, policy, manifest, pins.replace(pin.encode(), b"requests==1"))

    def test_V29(self):
        self.bad(11, raw.replace(b"--require-hashes", b""))

    def test_V30(self):
        self.bad(11, raw.replace(b"--only-binary=:all:", b""))

    def test_V31(self):
        for line in ("--extra-index-url https://PRIVATE.invalid", "--index-url PRIVATE",
                     "--only-binary=:all:", "--find-links PRIVATE", "--trusted-host PRIVATE"):
            self.bad(10, raw + b"\n" + line.encode())

    def test_V32(self):
        for line in (b"-r PRIVATE", b"-c PRIVATE", b"# PRIVATE\\", b"\x00", b"\xff"):
            self.bad(10, line + b"\n" + raw)

    def test_V33(self):
        for line in ("https://PRIVATE.invalid/a.whl", "./PRIVATE.whl", "requests @ file:///PRIVATE"):
            self.bad(2 if line.startswith("requests ") else 10, change(line))

    def test_V34(self):
        self.bad(10, change(req + " ; python_version=='3.12'"))
        self.bad(10, change(req.replace("requests", "requests[socks]")))

    def test_V35(self):
        for target in (["cpython", 3, 11, "win-amd64"], ["cpython", 3, 12, "linux-x86_64"],
                       ["pypy", 3, 12, "win-amd64"]):
            with patch.object(v, "runtime", return_value=target):
                self.reject(13, v.validate)

    def test_V36(self):
        for path in (v.POLICY, v.MANIFEST, v.PINS, v.DIRECT, v.CANDIDATE):
            def missing(p):
                if p == path:
                    raise FileNotFoundError("PRIVATE")
                return original(p)
            original = Path.read_bytes
            err = io.StringIO()
            with patch.object(Path, "read_bytes", missing), contextlib.redirect_stdout(err):
                self.assertEqual(v.main(), 1)
            self.assertEqual(err.getvalue().strip(), "HP-VAL-001 " + v.MESSAGES[0])


if __name__ == "__main__":
    unittest.main()
