"""Offline privacy regressions. No AWS session, installer or TV connection."""
from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
import os
from pathlib import Path
import runpy
import sys
import tempfile
import unittest
from unittest.mock import Mock, MagicMock, patch

from botocore.exceptions import ClientError, WaiterError

import settings
import sideload


TARGET = dict(account="234567890123", bucket="fixture-bucket", stack="FixtureStack", region="us-east-1")
ORIGIN = "https://fixture.execute-api.us-east-1.amazonaws.com"
PRIVATE = "Bearer fixture-secret Movies/fixture.mp4 " + ORIGIN + "?signature=fixture " + " ".join(TARGET.values())


def failure(code, message=PRIVATE):
    return ClientError({"Error": {"Code": code, "Message": message}}, "Fixture")


class Diagnostics(unittest.TestCase):
    def setUp(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.object(settings, "LOCAL", root))
        self.config = root / "config.json"
        self.config.write_text(json.dumps(TARGET))
        self.enterContext(patch.dict(os.environ, ROKU_MOVIES_TOKEN="fixture-secret"))
        self.enterContext(patch.object(sys, "argv", ["deploy-api.py", "--apply"]))
        session = self.enterContext(patch("settings.boto3.Session")).return_value
        self.cloud = session.client.return_value
        self.cloud.get_caller_identity.return_value = {"Account": TARGET["account"]}
        self.cloud.head_bucket.return_value = {"BucketRegion": TARGET["region"]}
        self.deploy = runpy.run_path(str(Path(__file__).with_name("deploy-api.py")))["main"]
        self.enterContext(patch("socket.socket.connect", side_effect=AssertionError("Network disabled")))

    def diagnostic(self, command, expected):
        output = io.StringIO()
        with redirect_stdout(output), redirect_stderr(output), self.assertRaises(SystemExit) as caught:
            command()
        self.assertIsInstance(caught.exception.code, str)
        text = output.getvalue() + caught.exception.code
        self.assertIn(expected, caught.exception.code)
        for marker in (*PRIVATE.split(), "https://", "signature=", "fixture.mp4", "Traceback",
                       "fixture-secret", str(self.config.parent)):
            self.assertNotIn(marker, text)
        return text

    def console(self, *chunks):
        package = b"fixture"
        session = self.enterContext(patch("requests.Session")).return_value
        state = self.enterContext(patch.object(sideload, "installer_state"))
        state.side_effect = [
            {"packages": []},
            {"messages": [{"text": "Install Success."}]},
            {"packages": [{"md5": hashlib.md5(package).hexdigest()}]},
        ]
        console = MagicMock()
        console.recv.side_effect = [*chunks, b""]
        self.enterContext(patch("socket.create_connection", return_value=console))
        return lambda: sideload.sideload("fixture", "fixture", package)

    def installer_error(self, code, *chunks):
        with patch.object(sideload, "main", side_effect=self.console(*chunks)):
            return self.diagnostic(sideload.cli, code)

    # Eight installer cases
    def test_private_filename(self):
        self.installer_error("ROKU102", b"runtime error Movies/fixture.mp4")

    def test_authorization(self):
        self.installer_error("ROKU102", b"runtime error Authorization: Bearer fixture-secret")

    def test_signed_link(self):
        self.installer_error("ROKU101", b"Syntax Error https://example.invalid/?signature=fixture")

    def test_token(self):
        self.installer_error("ROKU101", b"syntax error Token=fixture-secret")

    def test_packaged_source_only(self):
        text = self.installer_error("ROKU101", b"Syntax Error pkg:/components/Home.brs(42) Movies/fixture.mp4")
        self.assertIn("components/Home.brs(42)", text)

    def test_unlisted_and_traversal_paths(self):
        text = self.installer_error("ROKU102", b"runtime error pkg:/source/Other.brs(7) pkg:/../source/main.brs(3)")
        self.assertNotIn(".brs", text)

    def test_binary_and_split_error(self):
        self.installer_error("ROKU102", b"\xffRUNTIME er", b"ror\x00fixture-secret")

    def test_error_precedes_ready_marker(self):
        self.installer_error("ROKU102", b"runtime error\nSignal and Imagination home ready.")

    def new_stack(self):
        self.cloud.describe_stacks.side_effect = failure("ValidationError", PRIVATE + " does not exist")

    def existing_stack(self):
        stack = {"Tags": [{"Key": "Application", "Value": "SignalAndImagination"}],
                 "Outputs": [{"OutputKey": "ApiUrl", "OutputValue": ORIGIN}]}
        self.cloud.describe_stacks.return_value = {"Stacks": [stack]}
        (self.config.parent / "deployment.json").write_text(json.dumps({"target": TARGET, "endpoint": ORIGIN}))

    def waiter_failure(self, expected):
        self.cloud.get_waiter.return_value.wait.side_effect = WaiterError(
            name="fixture", reason=PRIVATE, last_response={"ResourceStatusReason": PRIVATE})
        self.diagnostic(self.deploy, expected)
        self.cloud.describe_stack_events.assert_not_called()

    # Eight deployment cases
    def test_stack_lookup_denied(self):
        self.cloud.describe_stacks.side_effect = failure("AccessDenied")
        self.diagnostic(self.deploy, "AWS101")
        self.cloud.create_stack.assert_not_called()

    def test_create_denied(self):
        self.new_stack()
        self.cloud.create_stack.side_effect = failure("AccessDeniedException")
        self.diagnostic(self.deploy, "AWS101")

    def test_create_service_error(self):
        self.new_stack()
        self.cloud.create_stack.side_effect = failure("LimitExceeded")
        self.diagnostic(self.deploy, "AWS102")

    def test_create_waiter_error(self):
        self.new_stack()
        self.waiter_failure("AWS102")

    def test_update_service_error(self):
        self.existing_stack()
        self.cloud.update_stack.side_effect = failure("ValidationError")
        self.diagnostic(self.deploy, "AWS103")

    def test_update_waiter_error(self):
        self.existing_stack()
        self.waiter_failure("AWS103")

    def test_verification_failure(self):
        self.existing_stack()
        first = self.cloud.describe_stacks.return_value
        self.cloud.describe_stacks.side_effect = [first, failure("ServiceUnavailable")]
        self.diagnostic(self.deploy, "AWS104")

    def test_expired_session(self):
        self.existing_stack()
        self.cloud.update_stack.side_effect = failure("ExpiredToken")
        self.diagnostic(self.deploy, "AWS101")

    # Four configuration and API cases
    def test_private_preview(self):
        output = io.StringIO()
        with patch.object(sys, "argv", ["deploy-api.py", "--preview"]), redirect_stdout(output), redirect_stderr(output):
            self.deploy()
        self.assertIn("Target details hidden", output.getvalue())
        for value in TARGET.values():
            self.assertNotIn(value, output.getvalue())
        self.cloud.describe_stacks.assert_not_called()

    def test_invalid_configuration(self):
        self.config.write_text(json.dumps({**TARGET, "extra": PRIVATE}))
        self.diagnostic(self.deploy, "CFG008")

    def test_network_error(self):
        with patch.object(sideload, "main", side_effect=sideload.requests.ConnectionError(PRIVATE)):
            self.diagnostic(sideload.cli, "Network check failed")

    def test_api_response_body(self):
        with patch.object(sys, "argv", ["sideload.py", "--check-api"]), \
                patch.object(sideload, "installed_endpoint", return_value=ORIGIN), \
                patch("requests.get", return_value=Mock(status_code=500, text=PRIVATE)), \
                patch("requests.post", return_value=Mock(status_code=400, text=PRIVATE)):
            self.diagnostic(sideload.cli, "Movie API check failed (500, 400, 500)")

    # Four exit and recovery cases
    def test_missing_startup_marker(self):
        text = self.installer_error("ROKU103", PRIVATE.encode())
        self.assertIn("before retrying", text)

    def test_unexpected_installer_failure(self):
        with patch.object(sideload, "main", side_effect=RuntimeError(PRIVATE)):
            self.diagnostic(sideload.cli, "Check package inputs")

    def test_unexpected_deployment_failure(self):
        self.cloud.describe_stacks.side_effect = ValueError(PRIVATE)
        self.diagnostic(self.deploy, "Check stack status")

    def test_successful_unlock_prompt(self):
        output = io.StringIO()
        with redirect_stdout(output):
            self.console(b"Signal and Imagination PIN unlock required.")()
        self.assertIn("waiting for your PIN", output.getvalue())


if __name__ == "__main__":
    unittest.main()
