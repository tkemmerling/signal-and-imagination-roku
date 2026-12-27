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


class OwnedArtwork(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Generate small solid-color fixtures with the already installed renderer dependency.
        def jpeg(width, height):
            return subprocess.check_output([
                "node", "-e", """
                const jpeg = require(process.argv[1])
                const width = +process.argv[2], height = +process.argv[3]
                process.stdout.write(jpeg.encode({width, height, data:Buffer.alloc(width*height*4, 99)}).data)
                """, str(settings.LOCAL / "node_modules/jpeg-js"), str(width), str(height)])
        cls.background = jpeg(1280, 720)
        cls.sheet = jpeg(880, 960)

    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        self.local = self.root / ".local"
        self.cache = self.local / "owned"
        images = self.cache / "images"
        images.mkdir(parents=True)
        self.poster = images / "sample.jpg"
        self.poster.write_bytes((HERE.parent / "images/splash-sd.jpg").read_bytes())
        self.bg = images / "sky.jpg"
        self.bg.write_bytes(self.background)
        self.sha = owned["digest"]
        self.name = self.sha(self.background) + ".jpg"
        self.texture = self.cache / "flow-v2" / (self.sha(self.sheet) + ".jpg")
        self.texture.parent.mkdir()
        self.texture.write_bytes(self.sheet)
        self.item = {"title": "Example", "poster": self.poster.name, "allowTransform": True,
                     "sha256": self.sha(self.poster.read_bytes())}
        self.manifest = {"source": "owned", "videos": {VIDEO: "1"}, "titles": {"1": self.item}}
        self.preview = self.cache / "flow-v2-preview.json"
        self.report = self.cache / "flow-v2-offline-preview.json"
        self.target = owned["TARGET"]
        self.objects = {}
        self.client = Mock()
        self.client.get_paginator.return_value.paginate.side_effect = self.pages
        self.client.get_object.side_effect = lambda Key, **kw: {"Body": io.BytesIO(self.objects[Key])}
        self.client.put_object.side_effect = self.put
        self.session = self.enterContext(patch.dict(owned["main"].__globals__, LOCAL=self.local,
            settings=Mock(side_effect=AssertionError), checked_session=Mock(side_effect=AssertionError),
            installed_endpoint=Mock(side_effect=AssertionError)))
        for call in ("socket.socket.connect", "socket.getaddrinfo", "boto3.client", "boto3.Session"):
            self.enterContext(patch(call, side_effect=AssertionError))

    def pages(self, **kwargs):
        return [{}] + [{"Contents": [{"Key": k, "ETag": '"' + hashlib.md5(v).hexdigest() + '"'}]}
                       for k, v in self.objects.items()]

    def put(self, Key, Body, **kwargs):
        if Key in self.objects:
            self.assertEqual(kwargs["IfMatch"], '"' + hashlib.md5(self.objects[Key]).hexdigest() + '"')
        else:
            self.assertEqual(kwargs["IfNoneMatch"], "*")
        self.objects[Key] = Body

    def backdrop(self):
        self.item["backdrop"] = {"file": self.bg.name, "sha256": self.sha(self.background), "allowPublish": True}
        return self.item["backdrop"]

    def receipt(self):
        raw = json.dumps(self.manifest).encode()
        (self.cache / "index.json").write_bytes(raw)
        (self.cache / "render.json").write_bytes(json.dumps({
            "manifest": self.sha(raw), "textures": {self.item["sha256"]: self.texture.stem}}).encode())

    def prepare(self):
        self.receipt()
        return owned["prepare"](self.cache)

    def run_cli(self, *args):
        self.receipt()
        with patch.object(sys, "argv", ["publish-flow.py", *args]):
            owned["main"]()

    def measure(self, success=True):
        self.receipt()
        scripts = self.root / "scripts"
        scripts.mkdir(exist_ok=True)
        for name in ("measure-backdrops.ps1", "publish-flow.py", "settings.py", "config_validation.py"):
            shutil.copyfile(HERE / name, scripts / name)
        shutil.copytree(settings.LOCAL / "node_modules/jpeg-js", self.local / "node_modules/jpeg-js",
                        dirs_exist_ok=True)
        result = subprocess.run(["pwsh", "-NoProfile", "-File", str(scripts / "measure-backdrops.ps1")],
                                capture_output=True)
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return json.loads((self.cache / "backdrop-levels.json").read_bytes())

    def publication(self, live=False):
        self.receipt()
        index_data, files, blocked, manifest = owned["build"](self.cache)
        self.assertFalse(blocked)
        owned["publish"](self.client, {"bucket": "test"}, self.cache, index_data, files, manifest, live)

    def test_A01_poster_only(self):
        result, files = self.prepare()
        self.assertEqual(result["titles"]["1"], {"title": "Example", "poster": next(iter(files))})

    def test_A02_no_background(self):
        self.item["overview"] = "Story"
        self.assertNotIn("backdrop", self.prepare()[0]["titles"]["1"])

    def test_A03_no_overview(self):
        self.backdrop()
        self.assertNotIn("overview", self.prepare()[0]["titles"]["1"])

    def test_A04_versions(self):
        self.manifest["videos"]["other.mkv"] = "1"
        self.backdrop()
        data, files = self.prepare()
        self.assertEqual((len(data["videos"]), len(data["titles"]), len(files)), (2, 1, 2))

    def test_A05_unmapped(self):
        data, _ = self.prepare()
        self.assertNotIn("Movies/Control.mp4", data["videos"])

    def test_A06_receipt(self):
        self.assertEqual(self.prepare(), owned["prepare"](self.cache))

    def test_B01_source(self):
        self.manifest["source"] = "tmdb"
        self.assertRaises(SystemExit, self.prepare)

    def test_B02_duplicate(self):
        self.receipt()
        (self.cache / "index.json").write_bytes(b'{"source":"owned","source":"owned"}')
        with self.assertRaisesRegex(SystemExit, "Duplicate"):
            owned["prepare"](self.cache)

    def test_B03_unknown(self):
        self.item["extra"] = True
        self.assertRaises(SystemExit, self.prepare)

    def test_B04_missing_title(self):
        self.manifest["videos"][VIDEO] = "absent"
        self.assertRaises(SystemExit, self.prepare)

    def test_B05_bad_keys(self):
        for key in ("../file.mp4", "_tmdb/a.mp4", "file.txt", "/x.mp4", "x//a.mkv", "a\\b.mp4"):
            self.manifest["videos"] = {key: "1"}
            self.assertRaises(SystemExit, self.prepare)

    def test_B06_permission_type(self):
        self.backdrop()["allowPublish"] = 1
        self.assertRaises(SystemExit, self.prepare)
        self.item.pop("backdrop")
        self.item["allowTransform"] = "true"
        self.assertRaises(SystemExit, self.prepare)

    def test_C01_image(self):
        self.backdrop()
        data, files = self.prepare()
        key = owned["PREFIX"] + "images/" + self.name
        self.assertEqual(data["titles"]["1"]["backdrop"], key)
        self.assertEqual(files[key], self.bg)

    def test_C02_no_permission(self):
        self.backdrop().pop("allowPublish")
        self.run_cli("--offline")
        self.assertEqual(json.loads(self.report.read_bytes())["missingBackdropApprovals"], ["1"])
        with self.assertRaisesRegex(SystemExit, "permission"):
            self.run_cli("--live")

    def test_C03_wrong_digest(self):
        self.backdrop()["sha256"] = "a" * 64
        self.assertRaises(SystemExit, self.prepare)

    def test_C04_missing_or_linked(self):
        self.backdrop()
        self.bg.unlink()
        self.assertRaises(SystemExit, self.prepare)
        original = self.root / "original.jpg"
        original.write_bytes(self.background)
        try:
            self.bg.hardlink_to(original)
        except PermissionError:
            # Restricted Windows runners can deny link creation. Simulate only the link count.
            self.bg.write_bytes(self.background)
            stat = Path.stat

            def linked(path, **kwargs):
                info = stat(path, **kwargs)
                if path == self.bg:
                    return Mock(st_nlink=2, st_mode=info.st_mode, st_size=info.st_size)
                return info

            self.enterContext(patch.object(Path, "stat", linked))
        with self.assertRaisesRegex(SystemExit, "linked"):
            self.prepare()

    def test_C05_path_escape(self):
        for name in ("../sky.jpg", str(self.bg), "sub/sky.jpg", r"..\sky.jpg"):
            self.backdrop()["file"] = name
            self.assertRaises(SystemExit, self.prepare)

    def test_C06_bad_image(self):
        for data in (b"\xff\xd8broken\xff\xd9", self.sheet, b"\xff\xd8" + bytes(8388608) + b"\xff\xd9"):
            self.bg.write_bytes(data)
            self.backdrop()["sha256"] = self.sha(data)
            with self.assertRaisesRegex(SystemExit, "JPEG"):
                self.prepare()

    def overview(self, text):
        self.item["overview"] = text
        self.assertEqual(self.prepare()[0]["titles"]["1"]["overview"], text)

    def test_D01_plain(self):
        self.overview("An example.")

    def test_D02_unicode(self):
        self.overview("Caf\u00e9\n\n\u2605\r\nFin.")

    def test_D03_limit(self):
        self.overview("\U0001f30d" * 2000)

    def test_D04_too_long(self):
        self.assertRaises(SystemExit, self.overview, "x" * 2001)

    def test_D05_invalid(self):
        for text in ("  ", None, 1, "a\x00b", "\ud800"):
            self.assertRaises(SystemExit, self.overview, text)

    def test_D06_scroll(self):
        self.overview("Opening line\n" + "A long synthetic story. " * 60 + "\nClosing line")

    def test_E01_legacy(self):
        (self.bg.parent / "w1280-a.jpg").write_bytes(self.background)
        self.assertIn("w1280-a.jpg", self.measure())

    def test_E02_hash(self):
        self.backdrop()
        levels = self.measure()
        self.assertEqual(list(levels), [self.name])
        self.assertEqual(len(levels[self.name]), 2)

    def test_E03_same_bytes(self):
        self.backdrop()
        (self.bg.parent / "w1280-a.jpg").write_bytes(self.background)
        levels = self.measure()
        self.assertEqual(levels["w1280-a.jpg"], levels[self.name])

    def test_E04_modified(self):
        self.backdrop()
        before = self.measure()
        stamp = self.bg.stat().st_mtime_ns
        self.bg.write_bytes(self.sheet)
        os.utime(self.bg, ns=(stamp, stamp))
        self.assertEqual(before, self.measure(False))

    def test_E05_stale(self):
        (self.cache / "backdrop-levels.json").write_bytes(b'{"old.jpg":[1,2]}')
        (self.bg.parent / self.name).write_bytes(self.background)
        self.assertEqual(self.measure(), {})

    def test_E06_missing_directory(self):
        shutil.rmtree(self.bg.parent)
        self.assertEqual(self.measure(), {})

    def test_F01_deduplicate(self):
        self.backdrop()
        self.manifest["titles"]["2"] = dict(self.item, title="Another")
        self.manifest["videos"]["another.mp4"] = "2"
        self.run_cli("--offline")
        assets = json.loads(self.report.read_bytes())["assets"]
        self.assertEqual(len(assets), 2)
        for record in assets.values():
            self.assertEqual(record["titles"], ["1", "2"])

    def test_F02_changed_poster(self):
        self.receipt()
        self.poster.write_bytes(b"changed")
        self.assertRaises(SystemExit, owned["prepare"], self.cache)

    def test_F03_changed_sheet(self):
        self.receipt()
        self.texture.write_bytes(b"changed")
        self.assertRaises(SystemExit, owned["prepare"], self.cache)

    def test_F04_changed_backdrop(self):
        self.backdrop()
        self.receipt()
        self.bg.write_bytes(self.sheet)
        self.assertRaises(SystemExit, owned["prepare"], self.cache)

    def test_F05_stale_receipt(self):
        self.receipt()
        self.item["overview"] = "New"
        (self.cache / "index.json").write_bytes(json.dumps(self.manifest).encode())
        with self.assertRaisesRegex(SystemExit, "freshly rendered"):
            owned["prepare"](self.cache)

    def test_F06_private_fields(self):
        self.backdrop()
        data, _ = self.prepare()
        title = data["titles"]["1"]
        self.assertEqual(set(title), {"poster", "backdrop", "title"})
        for key in ("poster", "backdrop"):
            self.assertRegex(title[key], r"^_tmdb/owned-v1/(flow-v2|images)/[a-f0-9]{64}\.jpg$")

    def test_G01_no_credentials(self):
        with patch.dict(os.environ, {k: v for k, v in os.environ.items() if not k.startswith("AWS_")}, clear=True):
            self.run_cli("--offline")
        self.assertFalse(json.loads(self.report.read_bytes())["destinationVerified"])

    def test_G02_no_session(self):
        self.run_cli("--offline")
        for key in ("settings", "checked_session", "installed_endpoint"):
            self.session[key].assert_not_called()

    def test_G03_no_network(self):
        with patch("socket.create_connection", side_effect=AssertionError) as connection:
            self.backdrop()
            self.run_cli("--offline")
            connection.assert_not_called()

    def test_G04_deterministic(self):
        self.run_cli("--offline")
        first = self.report.read_bytes()
        self.run_cli("--offline")
        self.assertEqual(first, self.report.read_bytes())
        self.assertFalse(self.preview.exists())

    def test_G05_exclusive(self):
        with self.assertRaises(SystemExit) as caught:
            self.run_cli("--live", "--offline")
        self.assertEqual(caught.exception.code, 2)

    def test_G06_offline_cannot_publish(self):
        self.run_cli("--offline")
        shutil.copyfile(self.report, self.preview)
        self.assertRaises(SystemExit, self.publication, True)
        self.client.put_object.assert_not_called()

    def test_H01_empty(self):
        self.backdrop()
        self.publication()
        self.client.put_object.assert_not_called()
        self.assertEqual(len(json.loads(self.preview.read_bytes())["pending"]), 2)
        self.publication(True)
        self.assertEqual(len(self.objects), 3)
        self.assertEqual(self.client.put_object.call_args.kwargs["Key"], self.target)

    def test_H02_reuse_conflict(self):
        key = next(iter(self.prepare()[1]))
        self.objects[key] = self.sheet
        self.publication()
        self.assertEqual(json.loads(self.preview.read_bytes())["pending"], [])
        self.objects[key] = b"other"
        self.assertRaises(SystemExit, self.publication)
        self.client.put_object.assert_not_called()

    def test_H03_protect(self):
        index_data, _ = self.prepare()
        for old in (dict(index_data, videos={"other.mp4": "1"}), dict(index_data, videos={VIDEO: "2"}),
                    dict(index_data, titles={"2": {}}), dict(index_data, titles={"1": {"overview": "old"}})):
            self.objects[self.target] = json.dumps(old).encode()
            self.assertRaises(SystemExit, self.publication)
        self.client.put_object.assert_not_called()

    def test_H04_stale(self):
        self.publication()
        self.item["overview"] = "Changed"
        self.assertRaises(SystemExit, self.publication, True)
        self.client.put_object.assert_not_called()
        self.publication()
        def concurrent(**kwargs):
            self.put(**kwargs)
            self.objects[self.target] = b"concurrent"
        self.client.put_object.side_effect = concurrent
        self.assertRaises(SystemExit, self.publication, True)
        self.assertEqual(self.objects[self.target], b"concurrent")

    def test_H05_incomplete(self):
        self.publication()
        self.client.put_object.side_effect = TimeoutError
        self.assertRaises(TimeoutError, self.publication, True)
        self.client.put_object.side_effect = lambda **kwargs: None
        self.assertRaises(SystemExit, self.publication, True)
        self.assertFalse(any(c.kwargs["Key"] == self.target for c in self.client.put_object.call_args_list))

    def test_H06_readback(self):
        before = json.dumps(self.prepare()[0]).encode()
        self.objects[self.target] = before
        self.item["overview"] = "Reviewed"
        self.publication()
        self.assertEqual((self.cache / ("previous-" + self.sha(before) + ".json")).read_bytes(), before)
        def mismatch(**kwargs):
            self.put(**kwargs)
            if kwargs["Key"] == self.target:
                self.objects[self.target] = b"unexpected"
        self.client.put_object.side_effect = mismatch
        with self.assertRaisesRegex(SystemExit, "Index verification"):
            self.publication(True)


if __name__ == "__main__":
    # Keep simulated operator output out of successful runs, but show it on failure.
    unittest.main(buffer=True)
