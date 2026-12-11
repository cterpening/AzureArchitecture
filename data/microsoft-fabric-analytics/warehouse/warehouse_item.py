"""Resolve a Warehouse item in the deployed workspace and optionally create it."""
import re
import time
from urllib.parse import urlencode
from uuid import UUID


def ensure(contract, name, create, request, pause=time.sleep):
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{1,63}", name):
        raise ValueError("Use a warehouse name of 2-64 letters, digits, underscores or hyphens.")
    workspace = str(UUID(contract["workspaceId"]))
    workspace_path = "workspaces/" + workspace

    def get(path):
        status, result, _ = request("GET", path)
        if status != 200:
            raise RuntimeError(f"Fabric GET {path} returned {status}")
        return result

    info = get(workspace_path)
    if (str(UUID(info["id"])) != workspace or str(UUID(info["workspaceIdentity"]["servicePrincipalId"])) !=
            str(UUID(contract["identityPrincipalId"]))):
        raise ValueError("The workspace identity differs from the Azure storage grant.")

    def lookup():
        token, seen = None, set()
        while True:
            page = get(workspace_path + "/items" + ("?" + urlencode({"continuationToken": token}) if token else ""))
            matches = [item for item in page["value"] if item["displayName"].casefold() == name.casefold()]
            for item in matches:
                if item["type"] != "Warehouse" or item["displayName"] != name:
                    raise ValueError("Another item occupies the requested name.")
                return str(UUID(item["id"]))
            token = page.get("continuationToken")
            if not token:
                return None
            if token in seen:
                raise RuntimeError("Fabric returned a repeated continuation token.")
            seen.add(token)

    item = lookup()
    if not item:
        if not create:
            raise ValueError("Warehouse is absent. Set --create-warehouse to provision it.")
        status, payload, headers = request("POST", workspace_path + "/warehouses", {"displayName": name})
        if status == 201:
            item = str(UUID(payload["id"]))
        elif status == 202:
            operation = "operations/" + str(UUID(headers["x-ms-operation-id"]))
            for _ in range(90):
                pause(max(1, int(headers.get("Retry-After", 2))))
                status, payload, headers = request("GET", operation)
                if status == 429:
                    continue
                if status != 200 or payload["status"] in {"Failed", "Cancelled", "Canceled"}:
                    raise RuntimeError("Warehouse provisioning failed.")
                if payload["status"] == "Succeeded":
                    break
            else:
                raise TimeoutError("Warehouse creation is still running. Retry with the same name.")
        elif payload.get("errorCode") != "ItemDisplayNameAlreadyInUse":
            raise RuntimeError(f"Fabric create warehouse returned {status}")
        if not item:
            for _ in range(20):
                item = lookup()
                if item:
                    break
                pause(2)
            else:
                raise TimeoutError("Warehouse item has not become visible. Retry with the same name.")
    record = get(f"{workspace_path}/warehouses/{item}")
    if (str(UUID(record["id"])) != item or str(UUID(record["workspaceId"])) != workspace or
            record["type"] != "Warehouse" or record["displayName"] != name):
        raise ValueError("The Warehouse item differs from the selected workspace and name.")
    endpoint = record["properties"]["connectionString"]
    if not re.fullmatch(r"[A-Za-z0-9-]+\.datawarehouse\.fabric\.microsoft\.com", endpoint):
        raise ValueError("Unexpected Fabric Warehouse SQL endpoint.")
    return endpoint


class Fabric:
    def __init__(self, credential):
        self.credential = credential

    def request(self, method, path, body=None):
        import requests
        token = self.credential.get_token("https://api.fabric.microsoft.com/.default").token
        with requests.request(method, "https://api.fabric.microsoft.com/v1/" + path, json=body,
                              headers={"Authorization": "Bearer " + token}, timeout=30, allow_redirects=False) as response:
            return response.status_code, response.json() if response.content else {}, response.headers
