"""Review, extract and promote the API contract with the pinned Microsoft CLI."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET

import yaml


ROOT = Path(__file__).resolve().parent
API = Path("apis/release-check")
ARTIFACTS = ROOT / "artifacts"
ALLOWED = {"apiInformation.json", "policy.xml", "specification.yaml", "specification.json"}


def review(directory, target=None):
    files = [p for p in directory.rglob("*") if p.is_file()]
    for path in files:
        if path.relative_to(directory) == API / "operations/get-status/operationInformation.json":
            operation = json.loads(path.read_text(encoding="utf-8-sig"))["properties"]
            if operation.get("method") != "GET" or operation.get("urlTemplate") != "/status":
                raise ValueError("The extracted operation and its OpenAPI route disagree.")
            continue
        if path.parent != directory / API or path.name not in ALLOWED:
            raise ValueError(f"Unexpected artifact in the release: {path.relative_to(directory)}")
    api = directory / API
    specs = list(api.glob("specification.*"))
    if len(specs) != 1:
        raise ValueError("Supply one API specification.")
    props = json.loads((api / "apiInformation.json").read_text(encoding="utf-8-sig"))["properties"]
    if target:
        override = yaml.safe_load((ROOT / (target + ".yaml")).read_text(encoding="utf-8"))
        if props.get("displayName") != override["apis"][0]["properties"]["displayName"]:
            raise ValueError("The target display name differs from its reviewed override.")
    if props.get("path") != "release-check" or props.get("protocols") != ["https"] or props.get("subscriptionRequired") is not True:
        raise ValueError("The release-check route requires HTTPS and an APIM subscription.")
    spec = yaml.safe_load(specs[0].read_text(encoding="utf-8-sig"))
    if not str(spec.get("openapi", "")).startswith("3.0.") or set(spec["paths"]) != {"/status"}:
        raise ValueError("The contracted /status path is missing or the OpenAPI version is unsupported.")
    status = spec["paths"]["/status"]
    get = status.get("get", {})
    response = get.get("responses", {}).get("200", {}).get("content", {}).get("application/json", {}).get("schema", {})
    if "$ref" in response:
        ref = response["$ref"]
        prefix = "#/components/schemas/"
        if not ref.startswith(prefix):
            raise ValueError("Use a local response schema.")
        response = spec.get("components", {}).get("schemas", {}).get(ref[len(prefix):], {})
    if (set(status) != {"get"} or get.get("operationId") != "get-status" or "parameters" in get
            or response.get("type") != "object" or "status" not in response.get("required", [])
            or response.get("properties", {}).get("status", {}).get("type") != "string"):
        raise ValueError("The GET operation or its required JSON status field is incompatible.")
    policy = ET.parse(api / "policy.xml").getroot()
    if policy.tag != "policies" or policy.find("inbound/base") is None:
        raise ValueError("The API policy must inherit its parent inbound policy.")
    # The sample's only operation is a synthetic response with no upstream service.
    reply = policy.find("inbound/return-response")
    if (reply is None or reply.find("set-status") is None or reply.find("set-status").get("code") != "200"
            or json.loads(reply.findtext("set-body", "null")) != {"status": "ready"}):
        raise ValueError("The release-check policy does not return the contracted response.")


def cli(action, target, directory):
    service = os.environ["APIM_SERVICE"]
    group = os.environ["APIM_GROUP"]
    subscription = os.environ["APIM_SUBSCRIPTION"]
    command = ["node", str(ROOT / "node_modules/@azure-tools/apiops-cli/dist/cli/index.js"),
               "extract" if action == "extract" else "publish", "--service-name", service,
               "--resource-group", group, "--subscription-id", subscription,
               "--filter", str(ROOT / "filter.yaml"), "--no-transitive"]
    if action == "extract":
        if directory.exists() and any(directory.iterdir()):
            raise ValueError("Extract into a new or empty directory before comparing with Git.")
        command.extend(["--output", str(directory)])
    else:
        review(directory)
        if target not in {"test", "production"}:
            raise ValueError("Use the reviewed test or production override.")
        command.extend(["--source", str(directory), "--overrides", str(ROOT / (target + ".yaml"))])
        if action == "preview":
            command.append("--dry-run")
    subprocess.run(command, check=True)
    if action == "extract":
        review(directory)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def smoke():
    service = os.environ["APIM_SERVICE"]
    if not re.fullmatch("[a-zA-Z0-9-]+", service):
        raise ValueError("Invalid public-cloud APIM gateway name.")
    url = f"https://{service}.azure-api.net/release-check/status"
    opener = urllib.request.build_opener(NoRedirect)
    try:
        with opener.open(url, timeout=20):
            raise ValueError("The gateway accepted an unauthenticated request.")
    except urllib.error.HTTPError as exc:
        if exc.code != 401:
            raise
    request = urllib.request.Request(url, headers={"Ocp-Apim-Subscription-Key": os.environ["APIM_TEST_KEY"]})
    with opener.open(request, timeout=20) as response:
        if response.status != 200 or json.load(response) != {"status": "ready"}:
            raise ValueError("The gateway response does not match the approved sample policy.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["review", "extract", "preview", "publish", "smoke"])
    parser.add_argument("--target", choices=["test", "production"])
    parser.add_argument("--directory", type=Path)
    args = parser.parse_args()
    if args.action == "review":
        review(args.directory or ARTIFACTS, args.target)
    elif args.action == "smoke":
        smoke()
    else:
        if args.action == "extract" and not args.directory:
            parser.error("extract requires a fresh --directory")
        cli(args.action, args.target, args.directory or ARTIFACTS)
