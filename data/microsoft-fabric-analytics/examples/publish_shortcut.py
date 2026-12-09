"""Preview or create a Files shortcut for an ADLS product or a NetApp object bucket."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import UUID

FABRIC_API = "https://api.fabric.microsoft.com"


class ContractError(ValueError):
    pass


def identifier(value):
    try:
        return str(UUID(str(value)))
    except ValueError as exc:
        raise ContractError("Expected a GUID for every Fabric, principal and tenant ID.") from exc


class NoRedirect(HTTPRedirectHandler):
    # Keep the bearer token on the requested API host.
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class FabricClient:
    def __init__(self, token, origin=FABRIC_API):
        self.token = token
        self.origin = origin
        self.http = build_opener(NoRedirect())

    def request(self, method, path, body=None):
        request = Request(self.origin + "/v1/" + path, method=method,
                          headers={"Authorization": "Bearer " + self.token, "Content-Type": "application/json"},
                          data=json.dumps(body).encode() if body is not None else None)
        try:
            with self.http.open(request, timeout=30) as response:
                return response.status, json.load(response)
        except HTTPError as response:
            with response:
                return response.code, {}


def cli_token(tenant):
    exe = shutil.which("az")
    if not exe:
        raise ContractError("Azure CLI is required. Sign in to the Fabric tenant first.")
    result = subprocess.run([exe, "account", "get-access-token", "--tenant", tenant,
                             "--resource", FABRIC_API, "--query", "accessToken", "--output", "tsv"],
                            capture_output=True, text=True, timeout=60)
    if result.returncode or not result.stdout.strip():
        raise ContractError("Azure CLI could not obtain a Fabric token for the contract tenant.")
    return result.stdout.strip()


def get(client, path, allow_missing=False):
    status, result = client.request("GET", path)
    if status == 404 and allow_missing:
        return None
    if status != 200:
        raise ContractError(f"GET {path} returned HTTP {status}. Check permissions or retry after throttling.")
    return result


def matches(existing, expected):
    target = existing.get("target", {}).get("adlsGen2", {})
    desired = expected["target"]["adlsGen2"]
    return (existing.get("name") == expected["name"] and existing.get("path") == "Files" and not existing.get("transform") and
            target.get("location", "").rstrip("/").lower() == desired["location"] and
            target.get("subpath", "").strip("/") == "published" and
            target.get("connectionId", "").lower() == desired["connectionId"])


def matches_bucket(existing, expected):
    actual = existing.get("target", {}).get("s3Compatible", {})
    wanted = expected["target"]["s3Compatible"]
    return (existing.get("name") == expected["name"] and existing.get("path") == expected["path"]
            and not existing.get("transform") and actual.get("bucket") == wanted["bucket"]
            and actual.get("subpath", "").rstrip("/") == wanted["subpath"].rstrip("/")
            and actual.get("location", "").rstrip("/").lower() == wanted["location"]
            and actual.get("connectionId", "").lower() == wanted["connectionId"])


def reconcile_bucket(client, contract, lakehouse_id, connection_id, name, apply):
    workspace_id, gateway_id = identifier(contract["workspaceId"]), identifier(contract["gatewayId"])
    lakehouse_id, connection_id = identifier(lakehouse_id), identifier(connection_id)
    endpoint, bucket = contract["endpoint"].lower(), contract["bucket"]
    if not re.fullmatch(r"https://(?:[a-z0-9-]+\.)+[a-z0-9-]+", endpoint):
        raise ContractError("Expected an HTTPS DNS endpoint without a path.")
    if not re.fullmatch(r"[a-z][a-z0-9-]{1,61}[a-z0-9]", bucket) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{0,63}", name):
        raise ContractError("Invalid bucket or shortcut name.")
    item = f"workspaces/{workspace_id}/items/{lakehouse_id}"
    lakehouse = get(client, item)
    if lakehouse.get("type") != "Lakehouse" or lakehouse.get("id", "").lower() != lakehouse_id:
        raise ContractError("Select a lakehouse in the intended workspace.")
    connection = get(client, "connections/" + connection_id)
    if (connection.get("id", "").lower() != connection_id or connection.get("gatewayId", "").lower() != gateway_id
            or connection.get("connectivityType") != "OnPremisesGateway"
            or (connection.get("connectionDetails") or {}).get("path", "").rstrip("/").lower() != endpoint):
        raise ContractError("Select the standard-mode gateway connection registered for this exact S3 endpoint.")
    expected = {"name": name, "path": "Files", "target": {"s3Compatible": {
        "location": endpoint, "bucket": bucket, "subpath": "/", "connectionId": connection_id}}}
    return ensure_shortcut(client, item, expected, matches_bucket, f"{endpoint}/{bucket}", apply)


def reconcile(client, contract, lakehouse_id, connection_id, name, apply=False):
    if contract.get("kind") == "netappS3":
        return reconcile_bucket(client, contract, lakehouse_id, connection_id, name, apply)
    workspace_id = identifier(contract["workspaceId"])
    principal_id = identifier(contract["identityPrincipalId"])
    account = contract["storageAccountName"]
    if not re.fullmatch(r"[a-z0-9]{3,24}", account) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{0,63}", name):
        raise ContractError("Invalid storage account or shortcut name.")
    lakehouse_id, connection_id = identifier(lakehouse_id), identifier(connection_id)
    workspace = "workspaces/" + workspace_id
    item = workspace + "/items/" + lakehouse_id
    info = get(client, workspace)
    if info["id"].lower() != workspace_id or (info.get("workspaceIdentity") or {}).get("servicePrincipalId", "").lower() != principal_id:
        raise ContractError("The workspace identity differs from the principal in the Azure deployment.")
    lakehouse = get(client, item)
    if lakehouse.get("type") != "Lakehouse" or lakehouse.get("id", "").lower() != lakehouse_id:
        raise ContractError("The destination must be the selected workspace's lakehouse.")
    endpoint = f"https://{account}.dfs.core.windows.net"
    connection = get(client, "connections/" + connection_id)
    if (connection.get("id", "").lower() != connection_id or
            (connection.get("credentialDetails") or {}).get("credentialType") != "WorkspaceIdentity" or
            (connection.get("connectionDetails") or {}).get("path", "").rstrip("/").lower() != endpoint):
        raise ContractError("Use a workspace-identity connection configured for the product's ADLS account root.")

    expected = {"path": "Files", "name": name, "target": {"adlsGen2": {
        "location": endpoint, "subpath": "/published", "connectionId": connection_id}}}
    return ensure_shortcut(client, item, expected, matches, endpoint + "/published", apply)


def ensure_shortcut(client, item, expected, same_target, destination, apply):
    name = expected["name"]
    lookup = f"{item}/shortcuts/Files/{name}"
    found = get(client, lookup, allow_missing=True)
    if found is not None:
        if not same_target(found, expected):
            raise ContractError("Another shortcut already occupies that name. Review its owner and target.")
        return "Already configured"
    if not apply:
        return f"Would create Files/{name} targeting {destination}"

    status, response = client.request("POST", item + "/shortcuts?shortcutConflictPolicy=Abort", expected)
    if status == 201 and same_target(response, expected):
        return "Created"
    # A competing publisher can win between the read and create. Re-read before reporting success.
    if status in (200, 201, 400, 409):
        found = get(client, lookup, allow_missing=True)
        if found is not None and same_target(found, expected):
            return "Already configured"
    raise ContractError(f"Shortcut creation returned HTTP {status} without confirming the expected target. "
                        "Check the connection and access, then rerun the preview.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("contract", type=Path, help="shortcut_contract Terraform output or shortcutContract Bicep output value")
    parser.add_argument("--lakehouse-id", required=True, type=identifier)
    parser.add_argument("--connection-id", required=True, type=identifier)
    parser.add_argument("--name", default="published_product")
    parser.add_argument("--apply", action="store_true", help="create after checking the live workspace, connection and target")
    args = parser.parse_args()
    try:
        contract = json.loads(args.contract.read_text(encoding="utf-8-sig"))
        if not isinstance(contract, dict) or not contract.get("tenantId"):
            raise ContractError("Export the enabled infrastructure shortcut contract before running the client.")
        token = cli_token(identifier(contract["tenantId"]))
        print(reconcile(FabricClient(token), contract, args.lakehouse_id, args.connection_id, args.name, args.apply))
    except (ValueError, KeyError, TypeError, URLError, OSError, subprocess.TimeoutExpired) as error:
        print(f"Fabric shortcut: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
