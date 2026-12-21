"""Exercise doctor.ps1 in disposable Windows checkouts without cloud or device access."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import venv


HERE = Path(__file__).resolve().parent


class SetupTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="setup test ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        scripts = self.root / "scripts"
        scripts.mkdir()
        for name in ("doctor.ps1", "setup-common.ps1", "package_files.py", "config_validation.py"):
            shutil.copyfile(HERE / name, scripts / name)
        self.listing = scripts / "package-files.txt"
        names = ["manifest", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"]
        self.listing.write_text("\n".join(names))
        for name in names:
            (self.root / name).touch()
        self.env = os.environ.copy()
        self.env["PATH"] = os.pathsep.join([str(Path(sys.executable).parent), os.environ["PATH"]])

    def run_doctor(self, code, *args):
        def snapshot():
            return {p.relative_to(self.root): (p.stat().st_mtime_ns, p.read_bytes() if p.is_file() else None)
                    for p in self.root.rglob("*")}

        before = snapshot()
        result = subprocess.run(
            [shutil.which("pwsh"), "-NoProfile", "-File", self.root / "scripts/doctor.ps1", *args],
            cwd=self.root / "scripts", env=self.env, capture_output=True, text=True, timeout=45)
        self.assertEqual(snapshot(), before)
        if code == 0 or not args:
            self.assertEqual(result.stderr, "")
        self.assertNotIn(str(self.root), result.stderr)
        self.assertNotIn("private-fixture", result.stderr)
        self.assertNotIn(str(self.root), result.stdout)
        self.assertNotIn("private-fixture", result.stdout)
        self.assertEqual(result.returncode, code, result.stdout)
        return result.stdout + result.stderr

    def test_clean_checkout(self):
        output = self.run_doctor(1)
        self.assertIn("[FAIL] Project Python", output)
        self.assertIn("[SKIP] Python modules", output)
        self.assertIn("[FAIL] Local tool .bin/brs.cmd", output)
        self.assertIn("[PASS] Default package files (4)", output)

    def test_missing_commands(self):
        self.env["PATH"] = str(self.root)
        output = self.run_doctor(1)
        for name in ("Python on PATH", "Node.js", "npm.cmd"):
            self.assertIn("[FAIL] " + name, output)
        self.assertIn("[SKIP] Package validation", output)

    def test_invalid_package(self):
        with self.listing.open("a") as listing:
            listing.write("\nimages/private-fixture.png")
        self.assertIn("[FAIL] Default package files", self.run_doctor(1))

    def test_duplicate_entry(self):
        with self.listing.open("a") as listing:
            listing.write("\nmanifest")
        self.assertIn("[FAIL] Default package files", self.run_doctor(1))

    def test_store_alias_first(self):
        alias = self.root / "Microsoft/WindowsApps"
        alias.mkdir(parents=True)
        (alias / "python.exe").touch()
        self.env["PATH"] = os.pathsep.join([str(alias), self.env["PATH"]])
        self.assertIn("[FAIL] Python on PATH", self.run_doctor(1))

    def test_ready_and_missing_module(self):
        env = self.root / ".venv"
        venv.EnvBuilder(with_pip=False).create(env)
        alias = self.root / "Microsoft/WindowsApps"
        alias.mkdir(parents=True)
        (alias / "python.exe").touch()
        self.assertIn("[FAIL] Project Python selected", self.run_doctor(1))
        self.env["PATH"] = os.pathsep.join([str(env / "Scripts"), self.env["PATH"], str(alias)])
        # Discovery fixtures only. The full offline suite exercises the real dependencies.
        for name in ("pip", "boto3", "requests"):
            (env / "Lib/site-packages" / (name + ".py")).write_text("raise Exception('private-fixture')")
        for name in (".bin/brs.cmd", ".bin/bsc.cmd", "jpeg-js/package.json"):
            file = self.root / ".local/node_modules" / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.touch()
        (self.root / ".local/config.json").write_text("private-fixture")
        self.assertIn("scripts/check.ps1", self.run_doctor(0))
        self.assertIn("CFG004", self.run_doctor(1, "-CheckConfig"))
        (self.root / ".local/config.json").write_text(
            '{"account":"012345678901","region":"us-west-2","stack":"Test","bucket":"private-fixture"}')
        self.assertIn("Defaulting to off", self.run_doctor(0, "-CheckConfig"))
        (env / "Lib/site-packages/requests.py").unlink()
        self.assertIn("[FAIL] Python module requests", self.run_doctor(1))


if __name__ == "__main__":
    unittest.main()
