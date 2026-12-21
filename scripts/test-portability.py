"""Offline checks for deployment, packaging and endpoint selection."""
import io
import json
import os
from pathlib import Path
import re
import runpy
import tempfile
import sys
import unittest
from unittest.mock import Mock, patch
from zipfile import ZipFile

import settings
import sideload


HERE = Path(__file__).resolve().parent
TARGET = dict(bucket="example-library", region="us-east-1", stack="Example", account="1" * 12)
ORIGIN = "https://example.execute-api.us-east-1.amazonaws.com"


class ReleasePackageTests(unittest.TestCase):
    def test_preview_version(self):
        root = HERE.parent
        fields = dict(line.split("=", 1) for line in
                      (root / "manifest").read_text(encoding="utf-8").splitlines() if "=" in line)
        version = ".".join(str(int(fields[key])) for key in
                           ("major_version", "minor_version", "build_version"))
        readme = (root / "README.md").read_text(encoding="utf-8")
        changes = (root / "CHANGELOG.md").read_text(encoding="utf-8")
        self.assertIn(f"[Build {version}](manifest)", readme)
        latest = next(line for line in changes.splitlines() if line.startswith("## v"))
        self.assertEqual(latest.split()[1], f"v{version}")

    @patch.object(sideload, "settings", return_value=TARGET)
    def test_offline_package(self, _settings):
        """Use the checkout's actual files and never load operator settings."""
        root = HERE.parent
        names = (HERE / "package-files.txt").read_text(encoding="utf-8").splitlines()
        generated = ["config/device.json", "config/backdrop-levels.json"]
        archive = sideload.build_package(ORIGIN, "fixture")
        with ZipFile(io.BytesIO(archive)) as package:
            self.assertIsNone(package.testzip())
            self.assertCountEqual(package.namelist(), names + generated)
            self.assertNotIn("images/tmdb.png", package.namelist())
            self.assertEqual(json.loads(package.read(generated[0])),
                             dict(endpoint=ORIGIN, token="fixture", metadata="off"))
            self.assertEqual(json.loads(package.read(generated[1])), {})
            for name in names:
                with self.subTest(path=name):
                    data = package.read(name)
                    self.assertEqual(data, (root / name).read_bytes())
                    if name == "manifest" or name.endswith((".brs", ".xml")):
                        # The optional attribution logo is loaded only in TMDB mode.
                        for ref in re.findall(r'pkg:/([\w./-]+\.\w+)', data.decode("utf-8")):
                            if ref != "images/tmdb.png":
                                self.assertIn(ref, package.namelist())


class PortabilityTests(unittest.TestCase):
    def setUp(self):
        (HERE.parent / ".local").mkdir(exist_ok=True)
        tmp = tempfile.TemporaryDirectory(dir=HERE.parent / ".local")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.local = self.root / ".local"
        self.local.mkdir()
        self.enterContext(patch.object(settings, "LOCAL", self.local))
        self.enterContext(patch.object(sideload, "ROOT", self.root))
        (self.local / "config.json").write_text(json.dumps(TARGET))

    @patch("settings.boto3.Session")
    def test_private_deployment_preview(self, factory):
        deploy = runpy.run_path(str(HERE / "deploy-api.py"))["main"]
        for show in (False, True):
            args = ["deploy-api.py", "--preview"] + (["--show-target"] if show else [])
            with patch.object(sys, "argv", args), patch("sys.stdout", new_callable=io.StringIO) as output:
                deploy()
            for value in TARGET.values():
                self.assertEqual(value in output.getvalue(), show)
        (self.local / "config.json").write_text('{"stack":"one","stack":"two"}')
        with patch.object(sys, "argv", ["deploy-api.py", "--apply"]), self.assertRaisesRegex(SystemExit, "CFG006"):
            deploy()
        factory.assert_not_called()

    def test_settings(self):
        self.assertEqual(settings.settings(), TARGET)
        for key, value in (("bucket", "*"), ("stack", "foo/bar"), ("region", "nowhere"),
                           ("account", 1), ("extra", "data")):
            (self.local / "config.json").write_text(json.dumps({**TARGET, key: value}))
            with self.assertRaises(SystemExit):
                settings.settings()
        (self.local / "config.json").unlink()
        with self.assertRaises(SystemExit):
            settings.settings()

    def test_endpoint(self):
        self.assertEqual(settings.validate_endpoint(ORIGIN, TARGET["region"]), ORIGIN)
        for url in (ORIGIN.replace("https", "http"), ORIGIN + ".example.org",
                    ORIGIN + "/path", ORIGIN + "?query", "https://other.example.org",
                    ORIGIN.replace("east", "west"), ORIGIN.replace("example", "user@example")):
            with self.assertRaises(SystemExit):
                settings.validate_endpoint(url, TARGET["region"])
        (self.local / "deployment.json").write_text(json.dumps({"target": TARGET, "endpoint": ORIGIN}))
        self.assertEqual(settings.installed_endpoint(TARGET), ORIGIN)
        with self.assertRaises(SystemExit):
            settings.installed_endpoint({**TARGET, "stack": "Other"})

    @patch("settings.boto3.Session")
    def test_wrong_account_or_region(self, factory):
        client = factory.return_value.client.return_value
        client.get_caller_identity.return_value = {"Account": "2" * 12}
        with self.assertRaises(SystemExit):
            settings.checked_session(TARGET)
        client.head_bucket.assert_not_called()
        client.get_caller_identity.return_value = {"Account": TARGET["account"]}
        client.head_bucket.return_value = {"BucketRegion": "us-west-2"}
        with self.assertRaises(SystemExit):
            settings.checked_session(TARGET)
        client.head_bucket.assert_called_once_with(Bucket=TARGET["bucket"], ExpectedBucketOwner=TARGET["account"])

    @patch("settings.boto3.Session")
    @patch.object(sys, "argv", ["deploy-api.py", "--apply"])
    def test_update_guard_and_endpoint(self, factory):
        cloud = factory.return_value.client.return_value
        cloud.get_caller_identity.return_value = {"Account": TARGET["account"]}
        cloud.head_bucket.return_value = {"BucketRegion": TARGET["region"]}
        stack = {"Outputs": [{"OutputKey": "ApiUrl", "OutputValue": ORIGIN}]}
        cloud.describe_stacks.return_value = {"Stacks": [stack]}
        deploy = runpy.run_path(str(HERE / "deploy-api.py"))["main"]
        with patch.dict(os.environ, ROKU_MOVIES_TOKEN="fixture"):
            with self.assertRaises(SystemExit):
                deploy()
        cloud.update_stack.assert_not_called()
        (self.local / "deployment.json").write_text(json.dumps({"target": TARGET, "endpoint": ORIGIN}))
        with patch.dict(os.environ, ROKU_MOVIES_TOKEN="fixture"):
            with self.assertRaisesRegex(SystemExit, "unrelated"):
                deploy()
        cloud.update_stack.assert_not_called()
        stack["Tags"] = [{"Key": "Application", "Value": "SignalAndImagination"}]
        with patch.dict(os.environ, ROKU_MOVIES_TOKEN="fixture"):
            deploy()
        cloud.update_stack.assert_called_once()
        self.assertEqual(settings.installed_endpoint(TARGET), ORIGIN)

    def test_package_allowlist(self):
        listing = self.root / "scripts/package-files.txt"
        listing.parent.mkdir()
        listing.write_bytes((HERE / listing.name).read_bytes())
        names = listing.read_text().splitlines()
        with self.assertRaisesRegex(RuntimeError, "Missing"):
            sideload.package_files()
        for name in names:
            file = self.root / name
            file.parent.mkdir(exist_ok=True)
            file.write_bytes(b"fixture")
        (self.root / "source/extra.brs").write_text("excluded")
        archive = sideload.build_package(ORIGIN, "fixture")
        with ZipFile(io.BytesIO(archive)) as package:
            self.assertCountEqual(package.namelist(), names + ["config/backdrop-levels.json", "config/device.json"])
            self.assertEqual(json.loads(package.read("config/device.json"))["endpoint"], ORIGIN)
        for notice in ("LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"):
            listing.write_text("\n".join(name for name in names if name != notice))
            with self.assertRaises(RuntimeError):
                sideload.package_files()
        listing.write_text("\n".join(names + ["../unlisted.txt"]))
        with self.assertRaises(RuntimeError):
            sideload.package_files()

    def test_redirects_disabled(self):
        redirect = Mock(status_code=302)
        with patch("requests.get", return_value=redirect) as get, patch("requests.post", return_value=redirect) as post:
            with self.assertRaises(RuntimeError):
                sideload.verify_api(ORIGIN, "fixture")
            for call in get.call_args_list + post.call_args_list:
                self.assertIs(call.kwargs["allow_redirects"], False)


if __name__ == "__main__":
    # Keep simulated operator output out of successful runs, but show it on failure.
    unittest.main(buffer=True)
