import hashlib
import json
import os
from contextlib import contextmanager
from pathlib import Path
import sys

from config_validation import preview
from settings import LOCAL, checked_session, deployment_target, installed_endpoint, settings, validate_endpoint
from botocore.exceptions import ClientError


ROOT = Path(__file__).resolve().parents[1]


@contextmanager
def deployment_step(code):
    # Report the operation without forwarding SDK exception text or stack events.
    try:
        yield
    except ClientError as error:
        if error.response.get("Error", {}).get("Code") in {
            "AccessDenied", "AccessDeniedException", "UnauthorizedOperation", "ExpiredToken",
        }:
            code = "AWS101"
    except Exception:
        pass
    else:
        return

    messages = {
        "AWS101": "Deployment authorization failed. Check your profile and permissions.",
        "AWS102": "Stack creation unconfirmed. Check CloudFormation before retrying.",
        "AWS103": "Stack update unconfirmed. Check CloudFormation before retrying.",
        "AWS104": "Deployment verification failed. Check stack status and local settings privately.",
    }
    raise SystemExit(f"[ERROR] {code} {messages[code]}") from None


def main():
    with deployment_step("AWS104"):
        deploy()


def deploy():
    cfg = settings()
    stack_name = cfg["stack"]
    mode = cfg.get("metadata", "off")
    if sys.argv[1:] in (["--preview"], ["--preview", "--show-target"]):
        preview(cfg, show_target="--show-target" in sys.argv)
        return
    if sys.argv[1:] != ["--apply"]:
        sys.exit("Run scripts/deploy-api.ps1 to preview or add -Apply to deploy.")
    session = checked_session(cfg)
    token = os.environ.pop("ROKU_MOVIES_TOKEN", "")
    if not token.strip():
        sys.exit("Use scripts/deploy-api.ps1 to supply the device token.")
    code = (ROOT / "api/movies.py").read_text(encoding="utf-8")
    template = (ROOT / "api/stack.yml").read_text(encoding="utf-8")
    cloud = session.client("cloudformation")
    options = {
        "StackName": stack_name,
        "TemplateBody": template.replace("MOVIE_HANDLER_SOURCE", json.dumps(code)),
        "Capabilities": ["CAPABILITY_IAM"],
        "Parameters": [
            {"ParameterKey": "MetadataMode", "ParameterValue": mode},
            {"ParameterKey": "MovieBucket", "ParameterValue": cfg["bucket"]},
            {"ParameterKey": "DeviceTokenHash", "ParameterValue": hashlib.sha256(token.encode()).hexdigest()},
        ],
    }
    try:
        existing = cloud.describe_stacks(StackName=stack_name)["Stacks"][0]
        endpoint = installed_endpoint(cfg, updating=True)
        if not any(o["OutputKey"] == "ApiUrl" and o["OutputValue"] == endpoint
                   for o in existing.get("Outputs", [])):
            sys.exit("Existing stack differs from the saved deployment.")
        if not any(t["Key"] == "Application" and t["Value"] == "SignalAndImagination"
                   for t in existing.get("Tags", [])):
            sys.exit("Refusing to update an unrelated stack. Choose a new stack name.")
    except ClientError as error:
        if error.response["Error"]["Code"] != "ValidationError" or "does not exist" not in str(error):
            raise
        if (LOCAL / "deployment.json").exists():
            sys.exit("A deployment already exists in this checkout. Check your target settings.")
        with deployment_step("AWS102"):
            cloud.create_stack(**options, Tags=[{"Key": "Application", "Value": "SignalAndImagination"}])
            wait_for_stack(cloud, "stack_create_complete", stack_name)
    else:
        with deployment_step("AWS103"):
            try:
                cloud.update_stack(**options)
            except ClientError as error:
                if "No updates are to be performed" not in str(error):
                    raise
            else:
                wait_for_stack(cloud, "stack_update_complete", stack_name)

    stack = cloud.describe_stacks(StackName=stack_name)["Stacks"][0]
    endpoint = next(output["OutputValue"] for output in stack["Outputs"] if output["OutputKey"] == "ApiUrl")
    validate_endpoint(endpoint, cfg["region"])
    temp = LOCAL / "deployment.tmp"
    temp.write_text(json.dumps({"target": deployment_target(cfg), "metadata": mode, "endpoint": endpoint}), encoding="utf-8")
    temp.replace(LOCAL / "deployment.json")
    print("Movie API deployment is ready.")


def wait_for_stack(cloud, waiter, stack_name):
    print("Waiting for CloudFormation to deploy the movie API.", flush=True)
    cloud.get_waiter(waiter).wait(StackName=stack_name, WaiterConfig={"Delay": 5, "MaxAttempts": 70})


if __name__ == "__main__":
    main()
