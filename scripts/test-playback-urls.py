"""URL-01 to URL-09 and URL-15. Exercise /play with an in-memory signing service."""
import hashlib
import io
import json
import os
from pathlib import Path
import runpy
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import Mock, patch

from botocore.exceptions import ClientError

KEY = "Movies/Synthetic A.mp4"
OTHER = "Movies/Synthetic B.mkv"
TOKEN = "fixture-only-token"
TTL = 14_400


class PlaybackLinks(unittest.TestCase):
    def setUp(self):
        self.now = 0
        self.credentials_end = 2 * TTL
        self.links = {}
        self.s3 = Mock()
        self.s3.generate_presigned_url.side_effect = self.sign
        self.enterContext(patch.dict(os.environ, MOVIE_BUCKET="fixture",
                                     DEVICE_TOKEN_SHA256=hashlib.sha256(TOKEN.encode()).hexdigest()))
        self.enterContext(patch("boto3.client", return_value=self.s3))
        self.handler = runpy.run_path(str(Path(__file__).resolve().parents[1] / "api/movies.py"))["handler"]

    def sign(self, operation, Params, ExpiresIn):
        self.assertEqual(operation, "get_object")
        self.assertEqual(Params["Bucket"], "fixture")
        link = f"https://fixture.invalid/{len(self.links)}?signature=synthetic"
        self.links[link] = (Params["Key"], min(self.now + ExpiresIn, self.credentials_end))
        return link

    def play(self, key=KEY, status=200):
        event = {"rawPath": "/play", "requestContext": {"http": {"method": "POST"}},
                 "headers": {"authorization": "Bearer " + TOKEN}, "body": json.dumps({"key": key})}
        response = self.handler(event, None)
        self.assertEqual(response["statusCode"], status)
        return json.loads(response["body"])

    def connect(self, link, offset=0):
        # Model authorization at request time. An open transfer keeps its own cursor.
        key, deadline = self.links[link]
        if self.now >= deadline:
            raise PermissionError("expired fixture")
        stream = io.BytesIO(key.encode())
        stream.seek(offset)
        return stream

    def test_01_lifetime(self):
        self.play()
        self.s3.head_object.assert_called_once_with(Bucket="fixture", Key=KEY)
        self.s3.generate_presigned_url.assert_called_once_with(
            "get_object", Params={"Bucket": "fixture", "Key": KEY}, ExpiresIn=TTL)

    def test_02_independent_signing(self):
        first = self.play()["url"]
        self.now += 1
        second = self.play()["url"]
        self.assertEqual(self.s3.generate_presigned_url.call_count, 2)
        self.assertEqual(self.links[first], (KEY, TTL))
        self.assertEqual(self.links[second], (KEY, TTL + 1))

    def test_03_versions(self):
        for key, fmt in ((KEY, "mp4"), (OTHER, "mkv")):
            data = self.play(key)
            self.assertEqual(data["format"], fmt)
            self.assertEqual(self.connect(data["url"]).read(), key.encode())

    def test_04_unavailable(self):
        for code in ("NoSuchKey", "AccessDenied"):
            self.s3.head_object.side_effect = ClientError({"Error": {"Code": code}}, "HeadObject")
            self.assertEqual(self.play(status=404), {"error": "The selected video is unavailable."})
        self.s3.generate_presigned_url.assert_not_called()

    def test_05_before_expiration(self):
        link = self.play()["url"]
        self.now = TTL - 1
        self.assertEqual(self.connect(link).read(), KEY.encode())

    def test_06_uninterrupted(self):
        stream = self.connect(self.play()["url"])
        start = stream.read(3)
        self.now = TTL + 1
        self.assertEqual(start + stream.read(), KEY.encode())
        self.assertEqual(self.s3.generate_presigned_url.call_count, 1)

    def test_07_range_after_expiration(self):
        link = self.play()["url"]
        self.assertEqual(self.connect(link, 5).tell(), 5)
        self.now = TTL + 1
        with self.assertRaises(PermissionError):
            self.connect(link, 5)

    def test_08_reconnect(self):
        link = self.play()["url"]
        stream = self.connect(link)
        prefix = stream.read(4)
        stream.close()
        self.now = TTL + 1
        with self.assertRaises(PermissionError):
            self.connect(link)
        resumed = self.connect(self.play()["url"], len(prefix))
        self.assertEqual(prefix + resumed.read(), KEY.encode())

    def test_09_short_credentials(self):
        self.credentials_end = 60
        link = self.play()["url"]
        self.now = 59
        self.assertEqual(self.connect(link).read(), KEY.encode())
        self.now = 61
        with self.assertRaises(PermissionError):
            self.connect(link)

    def test_15_private_diagnostics(self):
        output = io.StringIO()
        with redirect_stdout(output), redirect_stderr(output):
            link = self.play()["url"]
            self.s3.head_object.side_effect = ClientError({"Error": {"Code": "404"}}, "HeadObject")
            failure = self.play(status=404)
        diagnostics = output.getvalue() + json.dumps(failure)
        for marker in (TOKEN, link, "https://", "signature=", Path(KEY).name, "Bearer "):
            self.assertFalse(marker in diagnostics, "Private playback data in diagnostics")


if __name__ == "__main__":
    unittest.main()
