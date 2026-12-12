"""Two signing authorities, three independent Azurite accounts and the actual HTTP workload."""
import base64
from contextlib import ExitStack
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit
from unittest.mock import patch
from uuid import uuid4

from azure.core.exceptions import ResourceExistsError, ResourceNotFoundError, ServiceRequestError, ServiceResponseError
from azure.storage.blob import BlobServiceClient
from cryptography.hazmat.primitives.asymmetric import rsa
import jwt

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import app
import migrate as m

IMAGE = os.environ.get("AZURITE_IMAGE", "mcr.microsoft.com/azure-storage/azurite:3.35.0")
AUD = "https://storage.azure.com/"


def site(name, tenant, subscription, owner, hosted):
    group = f"rg-{name}"
    prefix = f"/subscriptions/{subscription}/resourceGroups/{group}/providers/"
    return {"tenant": tenant, "subscription": subscription, "resourceGroup": group, "cliConfig": name,
            "containerId": prefix + f"Microsoft.Storage/storageAccounts/{name}/blobServices/default/containers/pilot",
            "blobUrl": f"https://{name}.blob.core.windows.net/pilot/pilot.json", "ownerGroup": owner,
            "appId": prefix + "Microsoft.Web/sites/" + name if hosted else "", "appPrincipal": str(uuid4()) if hosted else "",
            "endpoint": f"https://{name}.azurewebsites.net/canary" if hosted else ""}


def exercise():
    source_tenant, target_tenant, owner_a, owner_b = [str(uuid4()) for _ in range(4)]
    src = site("pilotsource", source_tenant, str(uuid4()), owner_a, True)
    dst = site("pilotdest", target_tenant, str(uuid4()), owner_b, True)
    stage = site("pilotstage", source_tenant, str(uuid4()), owner_a, False)
    transferred = dict(stage, tenant=target_tenant, ownerGroup=owner_b)
    topology = {"source": src, "destination": dst, "sidecarBefore": stage, "sidecarAfter": transferred}
    current = {s["cliConfig"]: s for s in (src, stage, dst)}
    keys = {tid: rsa.generate_private_key(public_exponent=65537, key_size=2048) for tid in (source_tenant, target_tenant)}
    operators = {tid: str(uuid4()) for tid in keys}
    storage_keys = {name: base64.b64encode(secrets.token_bytes(64)).decode() for name in current}
    blob_clients = {}
    endpoint_routes = {}
    denied = []
    raw = (ROOT / "sample.json").read_bytes()
    identity_secret = secrets.token_urlsafe(24)
    cname = "tenant-pilot-" + uuid4().hex[:10]

    def token(tid, principal):
        return jwt.encode({"tid": tid, "oid": principal, "iss": f"https://sts.windows.net/{tid}/", "aud": AUD,
                           "exp": int(time.time()) + 300}, keys[tid], algorithm="RS256")

    class DataPlane(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            self.handle_data()

        def do_PUT(self):
            self.handle_data()

        def handle_data(self):
            uri = urlsplit(self.path)
            kind, name = uri.path.strip("/").split("/")
            s = current[name]
            if kind == "identity":
                if self.headers.get("X-IDENTITY-HEADER") != identity_secret or parse_qs(uri.query).get("resource") != [AUD]:
                    self.send_error(403)
                    return
                result = json.dumps({"access_token": token(s["tenant"], s["appPrincipal"])}).encode()
            else:
                bearer = self.headers.get("Authorization", "").removeprefix("Bearer ")
                try:
                    claims = jwt.decode(bearer, keys[s["tenant"]].public_key(), algorithms=["RS256"],
                                        audience=AUD, issuer=f"https://sts.windows.net/{s['tenant']}/",
                                        options={"require": ["exp", "iss", "tid", "oid", "aud"]})
                    assert claims["tid"] == s["tenant"]
                    oid = claims["oid"]
                    assert (oid == operators[s["tenant"]] or
                            (oid == s["appPrincipal"] and self.command == "GET"))
                except (AssertionError, jwt.InvalidTokenError):
                    denied.append(name)
                    self.send_error(403)
                    return
                try:
                    if self.command == "PUT":
                        if self.headers["If-None-Match"] != "*":
                            self.send_error(400)
                            return
                        blob_clients[name].upload_blob(self.rfile.read(int(self.headers["Content-Length"])), overwrite=False)
                        result = b""
                    else:
                        result = blob_clients[name].download_blob().readall()
                except ResourceExistsError:
                    self.send_error(412)
                    return
                except ResourceNotFoundError:
                    self.send_error(404)
                    return
            self.send_response(200)
            self.send_header("Content-Length", str(len(result)))
            self.end_headers()
            self.wfile.write(result)

    class FixtureAzure(m.Azure):
        def cli(self, s, *args):
            authority = current[s["cliConfig"]]
            if args[:2] == ("account", "show"):
                return {"id": authority["subscription"], "tenantId": authority["tenant"]}
            assert args == ("account", "get-access-token", "--resource", AUD)
            t = authority["tenant"]
            return {"tenant": t, "subscription": authority["subscription"], "accessToken": token(t, operators[t])}

        def rest(self, s, url):
            a = current[s["cliConfig"]]
            if "graph.microsoft.com" in url:
                return {"id": a["ownerGroup"], "securityEnabled": True}
            if "roleAssignments?" in url:
                def grant(oid, role, kind):
                    return {"properties": {"principalId": oid, "roleDefinitionId": "/roleDefinitions/" + role,
                                           "principalType": kind, "scope": a["containerId"]}}
                rows = [grant(a["ownerGroup"], m.CONTRIBUTOR, "Group")]
                if a["appPrincipal"]:
                    rows.append(grant(a["appPrincipal"], m.READER, "ServicePrincipal"))
                return {"value": rows}
            if "Microsoft.Web/sites" in url:
                return {"identity": {"tenantId": a["tenant"], "type": "SystemAssigned", "principalId": a["appPrincipal"]},
                        "properties": {"httpsOnly": True, "defaultHostName": urlsplit(a["endpoint"]).netloc}}
            if "/containers/pilot" in url:
                return {"id": a["containerId"], "properties": {"publicAccess": "None"}}
            return {"properties": {"allowSharedKeyAccess": False, "allowBlobPublicAccess": False}}

    def run(*args):
        return subprocess.run(args, capture_output=True, text=True, check=True, timeout=180,
                              env=dict(os.environ, AZURITE_ACCOUNTS=";".join(f"{k}:{v}" for k, v in storage_keys.items()))).stdout.strip()

    def server(stack, handler):
        result = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=result.serve_forever, daemon=True).start()
        stack.callback(result.server_close)
        stack.callback(result.shutdown)
        return result, f"http://127.0.0.1:{result.server_port}"

    def refuses(fn, types):
        try:
            fn()
        except types:
            return
        raise AssertionError("Invalid execution unexpectedly succeeded")

    with ExitStack() as stack:
        stack.callback(lambda: subprocess.run(["docker", "rm", "-f", "-v", cname], capture_output=True))
        run("docker", "create", "--name", cname, "-e", "AZURITE_ACCOUNTS", "-p", "127.0.0.1::10000", IMAGE,
            "azurite-blob", "--blobHost", "0.0.0.0", "--silent")
        run("docker", "start", cname)
        port = run("docker", "port", cname, "10000/tcp").split(":")[-1]
        for name in current:
            service = BlobServiceClient(f"http://127.0.0.1:{port}/{name}", credential=storage_keys[name], api_version="2023-11-03",
                                        retry_total=0, connection_timeout=3)
            deadline = time.monotonic() + 45
            while True:
                try:
                    service.create_container("pilot")
                    break
                except (ServiceRequestError, ServiceResponseError):
                    if time.monotonic() > deadline:
                        raise
                    time.sleep(.3)
            blob_clients[name] = service.get_blob_client("pilot", "pilot.json")
        blob_clients[src["cliConfig"]].upload_blob(raw)
        _, data_url = server(stack, DataPlane)
        for s in (src, dst):
            runtime, address = server(stack, app.Handler)
            name = s["cliConfig"]
            runtime.blob_url = data_url + "/blob/" + name
            runtime.identity_url = data_url + "/identity/" + name
            runtime.identity_header = identity_secret
            endpoint_routes[s["endpoint"]] = address + "/canary"
        live_http = m.http

        def route(method, url, **kwargs):
            for s in current.values():
                if url == s["blobUrl"]:
                    return live_http(method, data_url + "/blob/" + s["cliConfig"], **kwargs)
                if s["endpoint"] and url.startswith(s["endpoint"] + "?"):
                    return live_http(method, endpoint_routes[s["endpoint"]] + "?" + url.split("?", 1)[1], **kwargs)
            raise AssertionError(url)

        stack.enter_context(patch.object(m, "http", route))
        journal = Path(stack.enter_context(tempfile.TemporaryDirectory())) / "pilot.db"
        azure = FixtureAzure()

        def action(op):
            return m.workflow(op, topology, journal, azure)

        assert len(action("inventory")) == 2
        assert action("stage")["principal"] == src["appPrincipal"]
        action("stage")
        assert action("client")["sum"] == 44
        refuses(lambda: action("restore"), ValueError)
        refuses(lambda: action("cutover"), ValueError)
        current["pilotstage"] = transferred
        refuses(lambda: azure.inventory(stage), ValueError)
        for old, new in ((src, dst), (src, transferred), (dst, src)):
            headers = {"Authorization": "Bearer " + token(old["tenant"], old["appPrincipal"])}
            refuses(lambda: route("GET", new["blobUrl"], headers=headers), HTTPError)
        assert len(denied) == 3
        blob_clients["pilotdest"].upload_blob(b'{"values":[999]}')
        refuses(lambda: action("restore"), ValueError)
        blob_clients["pilotdest"].delete_blob()
        assert action("restore")["sha256"] == m.digest(raw)
        action("restore")
        assert action("cutover")["principal"] == dst["appPrincipal"]
        assert action("client")["tenant"] == target_tenant
        blob_clients["pilotsource"].upload_blob(b'{"values":[0]}', overwrite=True)
        refuses(lambda: action("rollback"), ValueError)
        assert action("client")["tenant"] == target_tenant
        blob_clients["pilotsource"].upload_blob(raw, overwrite=True)
        assert action("rollback")["principal"] == src["appPrincipal"]
        assert action("client")["tenant"] == source_tenant
    print("Passed two signed tenant boundaries, three Azurite accounts, App Service identity reads, staging, transfer, cutover and rollback.")


if __name__ == "__main__":
    exercise()
