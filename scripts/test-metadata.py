"""Offline metadata boundaries and API regression tests. No cloud credentials needed."""
import hashlib
import io
import json
import os
from pathlib import Path
import runpy
import sys
import subprocess
import shutil
import tempfile
import unittest
from unittest.mock import Mock, patch
from zipfile import ZipFile

from botocore.exceptions import ClientError
from retention import MANAGED, verify_retention
import sideload
import settings

HERE = Path(__file__).resolve().parent
NOW = 2_000_000_000
with patch("boto3.client"):
    api = runpy.run_path(str(HERE.parent / "api/movies.py"))["handler"]
importer = runpy.run_path(str(HERE / "cache-tmdb.py"))
owned = runpy.run_path(str(HERE / "publish-flow.py"))
VIDEO = "Movies/Example (2024).mp4"
IMAGE = MANAGED + "images/" + "a" * 64 + ".jpg"


def index():
    return {"source": "tmdb", "acquired": NOW, "videos": {VIDEO: "1"},
            "titles": {"1": {"title": "Example", "poster": IMAGE, "flow": 2}}}


def error(code):
    return ClientError({"Error": {"Code": code}}, "Fixture")


class Catalog(unittest.TestCase):
    def setUp(self):
        self.s3 = Mock()
        self.s3.list_objects_v2.return_value = {"Contents": [{"Key": VIDEO, "Size": 7}]}
        self.s3.get_paginator.return_value.paginate.return_value = [
            {"CommonPrefixes": [{"Prefix": "Movies/"}, {"Prefix": "_tmdb/"}]}]
        self.s3.generate_presigned_url.return_value = "fixture"
        self.enterContext(patch.dict(api.__globals__, S3=self.s3))
        self.enterContext(patch.dict(os.environ, MOVIE_BUCKET="test", METADATA_MODE="tmdb",
                                    DEVICE_TOKEN_SHA256=hashlib.sha256(b"fixture").hexdigest()))
        self.enterContext(patch("time.time", return_value=NOW))

    def call(self, status=200, video=None, auth="Bearer fixture", **params):
        event = {"rawPath": "/movies" if video is None else "/play",
                 "requestContext": {"http": {"method": "GET" if video is None else "POST"}},
                 "headers": {"authorization": auth}, "queryStringParameters": params,
                 "body": json.dumps({"key": video})}
        response = api(event, None)
        self.assertEqual(response["statusCode"], status)
        return json.loads(response["body"])

    def movie(self, data, mode="tmdb"):
        self.s3.get_object.return_value = {"Body": io.BytesIO(json.dumps(data).encode())}
        return self.call(metadata=mode)["movies"][0]

    def test_access(self):
        for auth in ("", "Bearer incorrect"):
            self.call(401, auth=auth)
        for key in ("../secret.mp4", "_tmdb/x.mp4", "x//a.mp4", "x.exe"):
            self.call(400, key)
        self.s3.head_object.assert_not_called()
        for key, expected in ((VIDEO, "mp4"), ("clip.m4v", "mp4"), ("clip.mkv", "mkv")):
            self.assertEqual(self.call(video=key)["format"], expected)

    def test_paging_and_collection(self):
        self.call(400, collection="_tmdb")
        self.call(400, collection="a/b")
        self.assertEqual(self.call()["collections"], ["Movies"])
        self.call(cursor="opaque", collection="Movies")
        self.s3.list_objects_v2.assert_called_with(Bucket="test", Prefix="Movies/",
                                                 MaxKeys=120, ContinuationToken="opaque")
        self.s3.list_objects_v2.side_effect = error("InvalidToken")
        self.call(400, cursor="old")

    def test_off_and_mismatches_skip_lookup(self):
        self.call()
        self.call(metadata="owned")
        self.call(metadata="flow-v2")
        os.environ["METADATA_MODE"] = "off"
        self.assertNotIn("tmdb", self.movie(index()))
        self.s3.get_object.assert_not_called()

    def test_missing_and_stale_fall_back(self):
        self.s3.get_object.side_effect = error("NoSuchKey")
        self.assertNotIn("tmdb", self.call(metadata="tmdb")["movies"][0])
        self.s3.get_object.side_effect = None
        for stamp in (None, NOW + 1, NOW - 149 * 86400, "yesterday"):
            self.assertNotIn("tmdb", self.movie({**index(), "acquired": stamp}))
        self.assertNotIn("tmdb", self.movie({"source": "owned"}))
        self.s3.generate_presigned_url.assert_not_called()

    def test_plain_only_and_owned_isolation(self):
        meta = self.movie(index())["tmdb"]
        self.assertNotIn("flow", meta)
        self.assertEqual(meta["poster"], "fixture")
        self.assertEqual(self.s3.generate_presigned_url.call_args.kwargs["Params"]["Key"], IMAGE)
        data = index()
        key = "_tmdb/owned-v1/flow-v2/" + "f" * 64 + ".jpg"
        data["titles"]["1"]["poster"] = key
        self.assertNotIn("poster", self.movie(data)["tmdb"])
        os.environ["METADATA_MODE"] = "owned"
        data["source"] = "owned"
        self.assertEqual(self.movie(data, "owned")["tmdb"]["flow"], 2)


class Boundaries(unittest.TestCase):
    def setUp(self):
        settings.LOCAL.mkdir(exist_ok=True)
        tmp = tempfile.TemporaryDirectory(dir=settings.LOCAL)
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()

    def test_retention(self):
        s3 = Mock()
        rule = {"Filter": {"Prefix": MANAGED}, "Expiration": {"Days": 150}, "Status": "Enabled"}
        s3.get_bucket_lifecycle_configuration.return_value = {"Rules": [rule]}
        for state in ("Enabled", "Suspended"):
            s3.get_bucket_versioning.return_value = {"Status": state}
            with self.assertRaises(SystemExit):
                verify_retention(s3, "fixture")
        s3.get_bucket_versioning.return_value = {}
        verify_retention(s3, "fixture")
        for change in ({"Status": "Disabled"}, {"Filter": {"Prefix": "_tmdb/"}},
                       {"Filter": {"Prefix": MANAGED, "ObjectSizeGreaterThan": 12}},
                       {"Expiration": {"Days": 180}}):
            s3.get_bucket_lifecycle_configuration.return_value = {"Rules": [{**rule, **change}]}
            with self.assertRaises(SystemExit):
                importer["publish"](s3, "fixture", Mock(), index(), {})
        s3.put_object.assert_not_called()

    def test_private_package(self):
        with patch.object(sideload, "ROOT", self.root):
            for name in ["scripts/package-files.txt"] + (HERE / "package-files.txt").read_text().splitlines():
                path = self.root / name
                path.parent.mkdir(exist_ok=True, parents=True)
                path.write_bytes((HERE.parent / name).read_bytes())
            with self.assertRaises(RuntimeError):
                sideload.package_files("tmdb")
            (self.root / "images/tmdb.png").write_bytes(b"fixture")
            for mode in ("off", "owned", "tmdb"):
                with patch.object(sideload, "settings", return_value={"metadata": mode, "region": "us-east-1"}):
                    data = sideload.build_package("https://fixture.execute-api.us-east-1.amazonaws.com", "fixture")
                    with ZipFile(io.BytesIO(data)) as z:
                        self.assertEqual("images/tmdb.png" in z.namelist(), mode == "tmdb")
                        self.assertEqual(json.loads(z.read("config/device.json"))["metadata"], mode)

    def test_unapproved_art(self):
        manifest = {"source": "owned", "titles": {"1": {"poster": "file.jpg"}}}
        raw = json.dumps(manifest).encode()
        (self.root / "index.json").write_bytes(raw)
        (self.root / "render.json").write_text(json.dumps({"manifest": hashlib.sha256(raw).hexdigest()}))
        with self.assertRaisesRegex(SystemExit, "rights"):
            owned["prepare"](self.root)

    def test_fresh_import_and_preview_guard(self):
        s3 = Mock()
        s3.get_paginator.return_value.paginate.return_value = [
            {"Contents": [{"Key": VIDEO, "Size": 10}, {"Key": "_tmdb/index.json", "Size": 1}]}]
        s3.get_bucket_versioning.return_value = {}
        s3.get_bucket_lifecycle_configuration.return_value = {"Rules": [
            {"Filter": {"Prefix": MANAGED}, "Expiration": {"Days": 150}, "Status": "Enabled"}]}
        connection = Mock()
        connection.client.return_value = s3
        cfg = {"metadata": "tmdb", "bucket": "fixture"}
        main = importer["main"]
        lookup = Mock(return_value={"id": 1, "title": "Private result", "poster": "/original.jpg"})
        self.enterContext(patch.dict(main.__globals__, CACHE=self.root, settings=lambda: cfg,
                                     installed_endpoint=Mock(), checked_session=lambda _: connection,
                                     fetch_title=lookup))
        self.enterContext(patch.dict(os.environ, TMDB_READ_TOKEN="fixture"))
        http = self.enterContext(patch("requests.Session")).return_value
        jpeg = (HERE.parent / "images/splash-sd.jpg").read_bytes()
        http.get.return_value = Mock(status_code=200, content=jpeg)
        with patch.object(sys, "argv", ["cache-tmdb.py"]):
            main()
        s3.put_object.assert_not_called()
        http.get.assert_not_called()
        self.assertEqual(sorted(p.name for p in self.root.iterdir()), ["plan-v1.json", "unmatched-v1.json"])
        self.assertNotIn("Private result", (self.root / "plan-v1.json").read_text())
        with patch.object(sys, "argv", ["cache-tmdb.py", "--live"]):
            original = lookup.return_value
            lookup.return_value = dict(original, title="changed")
            with self.assertRaisesRegex(SystemExit, "preview"):
                main()
            s3.put_object.assert_not_called()
            lookup.return_value = original
            main()
        image, metadata = s3.put_object.call_args_list
        self.assertEqual(image.kwargs["Body"], jpeg)
        self.assertTrue(image.kwargs["Key"].startswith(MANAGED + "images/"))
        self.assertEqual(metadata.kwargs["Key"], MANAGED + "index.json")
        self.assertEqual(metadata.kwargs["IfNoneMatch"], "*")
        data = json.loads(metadata.kwargs["Body"])
        self.assertIsInstance(data["acquired"], int)
        self.assertEqual(data["titles"]["1"]["poster"], image.kwargs["Key"])

    def test_real_renderer_and_publish_receipt(self):
        local = self.root / ".local"
        cache = local / "owned"
        images = cache / "images"
        images.mkdir(parents=True)
        script = self.root / "scripts/render-flow.cjs"
        script.parent.mkdir()
        shutil.copyfile(HERE / script.name, script)
        shutil.copytree(settings.LOCAL / "node_modules/jpeg-js", local / "node_modules/jpeg-js")
        shutil.copyfile(HERE / "config_validation.py", script.parent / "config_validation.py")
        config = local / "config.json"
        config.write_text('{"metadata":"owned"}')
        poster = images / "sample.jpg"
        shutil.copyfile(HERE.parent / "images/splash-sd.jpg", poster)
        info = {"title": "Example", "poster": poster.name, "sha256": owned["digest"](poster.read_bytes()),
                "allowTransform": False}
        manifest = {"source": "owned", "titles": {"example": info}, "videos": {VIDEO: "example"}}

        def render():
            (cache / "index.json").write_text(json.dumps(manifest))
            return subprocess.run(["node", str(script)], capture_output=True, text=True)

        self.assertIn("CFG101", render().stderr)
        config.write_text('{"metadata":"owned","metadata":"owned"}')
        self.assertIn("CFG006", render().stderr)
        self.assertFalse((cache / "flow-v2").exists())
        config.write_text(json.dumps(dict(account="1" * 12, region="us-east-1", bucket="test",
                                          stack="Example", metadata="owned")))
        self.assertIn("rights", render().stderr)
        self.assertFalse((cache / "flow-v2").exists())
        info["allowTransform"] = True
        result = render()
        self.assertEqual(result.returncode, 0, result.stderr)
        index_data, files = owned["prepare"](cache)
        self.assertEqual(len(files), 1)
        self.assertIn(index_data["titles"]["example"]["poster"], files)
        poster.write_bytes(b"changed")
        self.assertIn("SHA-256", render().stderr)
        with self.assertRaisesRegex(SystemExit, "changed"):
            owned["prepare"](cache)

    def test_mode_switch_preserves_target(self):
        with patch.object(settings, "LOCAL", self.root):
            target = {"account": "1" * 12, "stack": "Example", "region": "us-east-1", "bucket": "test"}
            url = "https://example.execute-api.us-east-1.amazonaws.com"
            (self.root / "deployment.json").write_text(json.dumps({"target": target, "endpoint": url}))
            cfg = dict(target, metadata="tmdb")
            self.assertEqual(settings.installed_endpoint(cfg, updating=True), url)
            with self.assertRaisesRegex(SystemExit, "mode"):
                settings.installed_endpoint(cfg)
            with self.assertRaisesRegex(SystemExit, "target"):
                settings.installed_endpoint(dict(cfg, bucket="other"), updating=True)

    def test_import_disabled_before_cloud(self):
        main = importer["main"]
        session = Mock()
        with patch.dict(main.__globals__, settings=lambda: {}, checked_session=session):
            with patch.object(sys, "argv", ["cache-tmdb.py", "--live"]), self.assertRaises(SystemExit):
                main()
        session.assert_not_called()

    def test_config_default(self):
        with patch.object(settings, "LOCAL", self.root):
            file = self.root / "config.json"
            cfg = dict(account="1" * 12, stack="Test", bucket="test", region="us-east-1")
            file.write_text(json.dumps(cfg))
            self.assertEqual(settings.settings().get("metadata", "off"), "off")
            file.write_text(json.dumps(dict(cfg, metadata="automatic")))
            with self.assertRaises(SystemExit):
                settings.settings()


if __name__ == "__main__":
    # Keep simulated operator output out of successful runs, but show it on failure.
    unittest.main(buffer=True)
