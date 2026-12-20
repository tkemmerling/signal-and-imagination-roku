import hashlib
import json
import os
from pathlib import Path
import sys

from settings import LOCAL, checked_session, deployment_target, installed_endpoint, settings, validate_endpoint
from botocore.exceptions import ClientError, WaiterError


ROOT = Path(__file__).resolve().parents[1]


def main():
    cfg = settings()
    stack_name = cfg["stack"]
    mode = cfg.get("metadata", "off")
    if sys.argv[1:] == ["--preview"]:
        print(f"Target account {cfg['account']}, region {cfg['region']}, bucket {cfg['bucket']}, stack {cfg['stack']}, metadata {mode}")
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
        cloud.create_stack(**options, Tags=[{"Key": "Application", "Value": "SignalAndImagination"}])
        waiter = "stack_create_complete"
    else:
        try:
            cloud.update_stack(**options)
        except ClientError as error:
            if "No updates are to be performed" not in str(error):
                raise
            waiter = None
        else:
            waiter = "stack_update_complete"

    if waiter:
        print("Waiting for CloudFormation to deploy the movie API.", flush=True)
        try:
            cloud.get_waiter(waiter).wait(StackName=stack_name, WaiterConfig={"Delay": 5, "MaxAttempts": 70})
        except WaiterError:
            for event in cloud.describe_stack_events(StackName=stack_name)["StackEvents"]:
                if event["ResourceStatus"] in ("CREATE_FAILED", "UPDATE_FAILED"):
                    print(event["LogicalResourceId"], event.get("ResourceStatusReason", ""))
            raise
    stack = cloud.describe_stacks(StackName=stack_name)["Stacks"][0]
    endpoint = next(output["OutputValue"] for output in stack["Outputs"] if output["OutputKey"] == "ApiUrl")
    validate_endpoint(endpoint, cfg["region"])
    temp = LOCAL / "deployment.tmp"
    temp.write_text(json.dumps({"target": deployment_target(cfg), "metadata": mode, "endpoint": endpoint}), encoding="utf-8")
    temp.replace(LOCAL / "deployment.json")
    print("Movie API deployment is ready.")


if __name__ == "__main__":
    main()
