"""Offline installer tests. Use disposable checkouts and stand-ins for pip and npm."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import venv

HERE = Path(__file__).resolve().parent


class InstallerTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="guided setup ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.local = self.root / ".local"
        self.local.mkdir()
        self.scripts = self.root / "scripts"
        self.scripts.mkdir()
        for script in ("setup.ps1", "setup-common.ps1", "doctor.ps1", "install-tools.ps1", "package_files.py"):
            shutil.copyfile(HERE / script, self.scripts / script)
        names = ["manifest", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"]
        (self.scripts / "package-files.txt").write_text("\n".join(names))
        for name in names:
            (self.root / name).touch()
        for name in ("config.json", "device-token.dpapi", "deployment.json"):
            (self.local / name).write_bytes(b"private-fixture")
        for name in ("requirements.txt", "tools/requirements.txt", "tools/package.json", "tools/package-lock.json"):
            (self.root / name).parent.mkdir(exist_ok=True)
            shutil.copyfile(HERE.parent / name, self.root / name)
        self.env = os.environ.copy()
        self.env["PATH"] = os.pathsep.join([str(self.root), str(Path(sys.executable).parent), self.env["PATH"]])
        (self.root / "npm.cmd").write_text("@echo private-fixture\n@exit /b 1\n")

    def invoke(self, *args, code=0, unchanged=True):
        def snapshot():
            return {p.relative_to(self.root): (p.stat().st_mtime_ns, p.read_bytes() if p.is_file() else None)
                    for p in self.root.rglob("*")}

        before = snapshot()
        result = subprocess.run(
            [shutil.which("pwsh"), "-NoProfile", "-File", self.scripts / "setup.ps1", *args],
            cwd=self.scripts, env=self.env, capture_output=True, text=True, timeout=60)
        self.assertNotIn("private-fixture", result.stdout + result.stderr)
        self.assertNotIn(str(self.root), result.stdout + result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertEqual(result.returncode, code, result.stdout)
        if unchanged:
            self.assertEqual(before, snapshot())
        for name in ("config.json", "device-token.dpapi", "deployment.json"):
            self.assertEqual((self.local / name).read_bytes(), b"private-fixture")
        return result.stdout

    def environment(self, complete=False):
        folder = self.root / ".venv"
        venv.EnvBuilder(with_pip=False).create(folder)
        site = folder / "Lib/site-packages"
        (site / "pip.py").write_text(
            "import sys\nprint('private-fixture')\nsys.exit(0 if sys.argv[-1] == 'check' else 1)\n")
        pins = ["pip==1"]
        if complete:
            pins.extend((self.root / "tools/requirements.txt").read_text().splitlines())
        for pin in pins:
            name, version = pin.split("==")
            info = site / f"{name}-{version}.dist-info"
            info.mkdir()
            (info / "METADATA").write_text(f"Name: {name}\nVersion: {version}\n")
        return site

    def installed_tools(self):
        # Model installed versions from the real lockfile without downloading packages.
        modules = self.local / "node_modules"
        for name in ("package.json", "package-lock.json"):
            shutil.copyfile(self.root / "tools" / name, self.local / name)
        lock = json.loads((self.local / "package-lock.json").read_bytes())
        for name, package in lock["packages"].items():
            if name and "win32" in package.get("os", ["win32"]):
                folder = self.local / name
                folder.mkdir(parents=True, exist_ok=True)
                (folder / "package.json").write_text(json.dumps({"version": package["version"]}))
        for name in (".bin/brs.cmd", ".bin/bsc.cmd", "@rokucommunity/brs/bin/cli.js",
                     "brighterscript/dist/cli.js", "jpeg-js/index.js"):
            file = modules / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.touch()
        return modules

    def test_incomplete_tools_block_preview_and_apply(self):
        # Keep even a regression on the local pip stand-in, away from registries.
        site = self.environment(complete=True)
        for name in ("boto3.py", "requests.py"):
            (site / name).touch()
        modules = self.installed_tools()
        self.assertIn("[REUSE] Locked JavaScript tools", self.invoke())
        for name in ("jpeg-js/index.js", "@rokucommunity/brs/bin/cli.js",
                     "brighterscript/dist/cli.js", ".bin/brs.cmd", ".bin/bsc.cmd"):
            with self.subTest(name=name):
                file = modules / name
                file.unlink()
                for args in ([], ["-Apply"]):
                    output = self.invoke(*args, code=1)
                    self.assertIn("Incomplete or incompatible JavaScript tools", output)
                    self.assertNotIn("[REUSE] Locked JavaScript tools", output)
                file.touch()
        self.assertIn("[REUSE] Locked JavaScript tools", self.invoke("-Apply"))

    def test_linked_entry_blocks_installation(self):
        self.environment(complete=True)
        modules = self.installed_tools()
        entry = modules / "jpeg-js/index.js"
        entry.unlink()
        os.link(modules / "jpeg-js/package.json", entry)
        self.assertIn("Incomplete or incompatible JavaScript tools", self.invoke("-Apply", code=1))

    def test_preview_and_help(self):
        self.assertIn("[CREATE]", self.invoke())
        self.assertIn("-Apply", self.invoke("-Help"))

    def test_missing_prerequisites(self):
        self.env["PATH"] = str(self.scripts)
        output = self.invoke("-Apply", code=1)
        for name in ("Python on PATH", "Node.js", "npm.cmd"):
            self.assertIn("[FAIL] " + name, output)

    def test_wrong_versions(self):
        # Simulate otherwise available programs returning unsupported versions.
        with (self.scripts / "setup-common.ps1").open("a") as source:
            source.write("""
function Get-ProbeResult($Program, $Arguments, $Pattern) {
    if ($Program -eq 'node.exe') { return 'v18.0.0' }
    return 'Python 3.11.0'
}
""")
        output = self.invoke("-Apply", code=1)
        self.assertIn("[FAIL] Node.js (v18.0.0)", output)
        self.assertIn("[FAIL] Python on PATH (Python 3.11.0)", output)

    def test_broken_environment(self):
        (self.root / ".venv").mkdir()
        self.assertIn("incompatible", self.invoke("-Apply", code=1))

    def test_interrupted_npm_stage(self):
        stage = self.local / "npm-stage-abandoned"
        stage.mkdir()
        (stage / "package.json").write_text("private-fixture")
        self.assertIn("[INSTALL] Locked JavaScript tools", self.invoke())

    def test_foreign_project_and_partial_install(self):
        manifest = self.local / "package.json"
        manifest.write_text("private-fixture")
        self.assertIn("conflicting", self.invoke("-Apply", code=1))
        manifest.unlink()
        (self.local / "node_modules").mkdir()
        self.assertIn("conflicting", self.invoke(code=1))

    def test_incompatible_python(self):
        site = self.environment(complete=True)
        info = next(site.glob("requests-*.dist-info")) / "METADATA"
        info.write_text("Name: requests\nVersion: 0\n")
        self.assertIn("incompatible", self.invoke("-Apply", code=1))

    def test_linked_directory(self):
        target = self.root / "other"
        target.mkdir()
        link = self.local / "node_modules"
        subprocess.run(["cmd.exe", "/d", "/c", "mklink", "/J", str(link), str(target)],
                       check=True, capture_output=True)
        self.assertIn("linked", self.invoke(code=1))

    def test_pip_failure(self):
        self.environment()
        self.assertIn("[INSTALL] Project Python", self.invoke())
        self.assertIn("Python installation failed", self.invoke("-Apply", code=1))

    def test_npm_failure_can_retry(self):
        self.environment(complete=True)
        self.assertIn("JavaScript installation failed", self.invoke("-Apply", code=1, unchanged=False))
        self.assertFalse((self.local / "node_modules").exists())
        self.assertFalse((self.local / "package.json").exists())
        self.assertIn("[REUSE] Project Python", self.invoke())


if __name__ == "__main__":
    unittest.main()
