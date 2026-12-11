"""Provision or verify a selective Fabric mirror, then reconcile its SQL endpoint with source controls."""
import argparse
import base64
from contextlib import closing
import json
from pathlib import Path
import re
import sys
import time
from urllib.parse import urlencode
from uuid import UUID

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "microsoft-fabric-analytics" / "warehouse"))
from warehouse_item import Fabric
from reporting import report

SCHEMA = ("https://developer.microsoft.com/json-schemas/fabric/item/mirroredAzureDatabricksCatalog/"
          "definition/mirroredAzureDatabricksCatalogDefinition/1.0.0/schema.json")
TYPE = "MirroredAzureDatabricksCatalog"


def specification(contract):
    name = contract["catalogName"]
    if not re.fullmatch("[a-z][a-z0-9_]{1,62}", name):
        raise ValueError("Invalid Unity Catalog name.")
    table = {"name": "daily_channel_sales", "mirroringMode": "Full"}
    schema = {"name": "reporting", "mirroringMode": "Partial", "tables": [table]}
    return {"$schema":SCHEMA, "catalogName":name, "autoSync":"Enabled", "mirroringMode":"Partial",
            "databricksWorkspaceConnectionId":str(UUID(contract["databricksWorkspaceConnectionId"])),
            "storageConnectionId":str(UUID(contract["storageConnectionId"])), "mirrorConfiguration":{"schemas":[schema]}}


def provision(contract, name, create, request, pause=time.sleep):
    if not re.fullmatch("[A-Za-z][A-Za-z0-9_-]{1,63}", name):
        raise ValueError("Invalid Fabric item name.")
    workspace = str(UUID(contract["workspaceId"]))
    root = "workspaces/" + workspace
    expected = specification(contract)

    def call(method, path, body=None):
        for _ in range(10):
            status, result, headers = request(method, path, body)
            if status != 429:
                return status, result, headers
            pause(max(1, int(headers.get("Retry-After", 5))))
        raise TimeoutError("Fabric rate limit persisted.")

    def completed(method, path, body=None, accept=(200,), result_needed=True):
        status, result, headers = call(method, path, body)
        if status in accept:
            return result
        if status != 202:
            raise RuntimeError(f"Fabric {method} {path}: {status} {result.get('errorCode', '')}")
        operation = "operations/" + str(UUID(headers["x-ms-operation-id"]))
        for _ in range(90):
            pause(max(1, int(headers.get("Retry-After", 2))))
            status, progress, headers = call("GET", operation)
            if status != 200 or progress["status"] in ("Failed","Cancelled","Canceled"):
                raise RuntimeError("Fabric operation failed.")
            if progress["status"] == "Succeeded":
                if not result_needed:
                    return {}
                status, result, _ = call("GET", operation + "/result")
                if status != 200:
                    raise RuntimeError("Fabric operation result was unavailable.")
                return result
        raise TimeoutError("Fabric asynchronous operation still running.")

    def find():
        seen = set()
        page = root + "/items"
        while True:
            values = completed("GET", page)
            for item in values["value"]:
                if item["displayName"].casefold() == name.casefold():
                    if item["type"] != TYPE or item["displayName"] != name:
                        raise ValueError("Another Fabric item occupies that name.")
                    return str(UUID(item["id"]))
            token = values.get("continuationToken")
            if not token:
                return None
            if token in seen:
                raise RuntimeError("Repeated Fabric continuation token.")
            seen.add(token)
            page = root + "/items?" + urlencode({"continuationToken":token})

    resource = root + "/mirroredAzureDatabricksCatalogs"
    item_id = find()
    if not item_id and create:
        definition = {"parts":[{"path":"definition.json","payloadType":"InlineBase64",
                                "payload":base64.b64encode(json.dumps(expected).encode()).decode()}]}
        completed("POST", resource, {"displayName":name,"definition":definition}, accept=(201,), result_needed=False)
        for _ in range(20):
            item_id = find()
            if item_id:
                break
            pause(2)
    if not item_id:
        raise ValueError("Fabric mirror absent. Use --create on first deployment.")
    path = resource + "/" + item_id
    parts = completed("POST", path + "/getDefinition")["definition"]["parts"]
    part, = [p for p in parts if p["path"] == "definition.json" and p["payloadType"] == "InlineBase64"]
    actual = json.loads(base64.b64decode(part["payload"], validate=True))
    if any(actual.get(key) != value for key,value in expected.items() if key != "$schema"):
        raise ValueError("Existing mirror does not match the selective source, table and connection definition.")
    for _ in range(90):
        item = completed("GET", path)
        if (item["workspaceId"], item["id"], item["type"], item["displayName"]) != (workspace, item_id, TYPE, name):
            raise ValueError("Unexpected Fabric item.")
        props = item["properties"]
        state = props.get("syncDetails", {}).get("status")
        if state == "Failed":
            raise RuntimeError("Fabric catalog synchronization failed.")
        endpoint = props.get("sqlEndpointProperties", {}).get("connectionString")
        if state == "Success" and endpoint:
            if not re.fullmatch(r"[A-Za-z0-9-]+\.datawarehouse\.fabric\.microsoft\.com", endpoint):
                raise ValueError("Unexpected Fabric SQL endpoint.")
            return endpoint
        pause(5)
    raise TimeoutError("Fabric catalog metadata or SQL endpoint is not ready.")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("contract", type=Path)
    cli.add_argument("--item", required=True)
    cli.add_argument("--create", action="store_true")
    cli.add_argument("--expected", type=Path, required=True)
    args = cli.parse_args()
    from azure.identity import DefaultAzureCredential
    import certifi
    import pytds
    credential = DefaultAzureCredential()
    endpoint = provision(json.loads(args.contract.read_text(encoding="utf-8-sig")), args.item, args.create,
                         Fabric(credential).request)
    with closing(pytds.connect(endpoint, database=args.item, cafile=certifi.where(), validate_host=True, timeout=90,
                               access_token_callable=lambda:credential.get_token("https://database.windows.net/.default").token)) as conn:
        print(json.dumps(report(conn, json.loads(args.expected.read_text()))))
