"""Exercise the real REST client against a loopback Fabric API fixture."""
from contextlib import contextmanager
from copy import deepcopy
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import sys
from threading import Thread
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "examples"))
from publish_shortcut import ContractError, FabricClient, reconcile

WORKSPACE = "00000000-0000-0000-0000-000000000011"
IDENTITY = "00000000-0000-0000-0000-000000000022"
ITEM = "00000000-0000-0000-0000-000000000033"
CONNECTION = "00000000-0000-0000-0000-000000000044"
ENDPOINT = "https://meshproductexample.dfs.core.windows.net"
CONTRACT = {"workspaceId": WORKSPACE, "identityPrincipalId": IDENTITY, "storageAccountName": "meshproductexample"}
WORKSPACE_URL = "/v1/workspaces/" + WORKSPACE
ITEM_URL = WORKSPACE_URL + "/items/" + ITEM
LOOKUP = ITEM_URL + "/shortcuts/Files/published_product"
POST = ITEM_URL + "/shortcuts?shortcutConflictPolicy=Abort"
EXPECTED = {"name": "published_product", "path": "Files", "target": {"adlsGen2": {
    "location": ENDPOINT, "subpath": "/published", "connectionId": CONNECTION}}}


@contextmanager
def local_fabric():
    connection = "/v1/connections/" + CONNECTION
    records = {WORKSPACE_URL: {"id": WORKSPACE, "workspaceIdentity": {"servicePrincipalId": IDENTITY}},
               ITEM_URL: {"id": ITEM, "type": "Lakehouse"},
               connection: {"id": CONNECTION, "connectionDetails": {"path": ENDPOINT + "/"},
                            "credentialDetails": {"credentialType": "WorkspaceIdentity"}}}
    state = {"records": records, "writes": [], "conflict": False, "deny": None}

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send_json(self, status, value):
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(value).encode())

        def do_GET(self):
            if self.headers["Authorization"] != "Bearer fixture-token" or self.path == state["deny"]:
                self.send_json(403, {})
            elif self.path in records:
                self.send_json(200, records[self.path])
            else:
                self.send_json(404, {})

        def do_POST(self):
            if self.path != POST or self.headers["Authorization"] != "Bearer fixture-token":
                self.send_json(403, {})
                return
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            state["writes"].append(body)
            if body != state.get("expected", EXPECTED):
                self.send_json(400, {})
                return
            result = deepcopy(body)
            result["target"]["type"] = "S3Compatible" if "s3Compatible" in body["target"] else "AdlsGen2"
            records[LOOKUP] = result
            self.send_json(409 if state["conflict"] else 201, {} if state["conflict"] else result)

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        thread = Thread(target=server.serve_forever, kwargs={"poll_interval": 0.02})
        thread.start()
        try:
            yield FabricClient("fixture-token", f"http://127.0.0.1:{server.server_port}"), state
        finally:
            server.shutdown()
            thread.join()


def publish(client, apply=True):
    return reconcile(client, CONTRACT, ITEM, CONNECTION, "published_product", apply)


class ShortcutTests(unittest.TestCase):
    def test_preview_create_and_repeat(self):
        with local_fabric() as (client, state):
            self.assertIn(ENDPOINT + "/published", publish(client, False))
            self.assertFalse(state["writes"])
            self.assertEqual(publish(client), "Created")
            self.assertEqual(publish(client), "Already configured")
            self.assertEqual(state["writes"], [EXPECTED])

    def test_concurrent_creation_preserves_the_same_target(self):
        with local_fabric() as (client, state):
            state["conflict"] = True
            self.assertEqual(publish(client), "Already configured")
            self.assertEqual(state["writes"], [EXPECTED])

    def test_existing_shortcut_cannot_be_retargeted(self):
        for change in ("subpath", "connectionId", "transform"):
            with self.subTest(change=change), local_fabric() as (client, state):
                found = deepcopy(EXPECTED)
                if change == "transform":
                    found["transform"] = {"type": "CsvToDelta"}
                else:
                    found["target"]["adlsGen2"][change] = "different"
                state["records"][LOOKUP] = found
                with self.assertRaisesRegex(ContractError, "Another shortcut"):
                    publish(client)
                self.assertFalse(state["writes"])

    def test_credentials_and_item_and_workspace_boundaries(self):
        cases = [(WORKSPACE_URL, {"workspaceIdentity": {"servicePrincipalId": ITEM}, "id": WORKSPACE}),
                 (ITEM_URL, {"type": "Warehouse", "id": ITEM}),
                 ("/v1/connections/" + CONNECTION, {"id": CONNECTION, "credentialDetails": {"credentialType": "Key"},
                                                    "connectionDetails": {"path": ENDPOINT}}),
                 ("/v1/connections/" + CONNECTION, {"id": CONNECTION, "credentialDetails": {"credentialType": "WorkspaceIdentity"},
                                                    "connectionDetails": {"path": "https://other.dfs.core.windows.net"}})]
        for path, value in cases:
            with self.subTest(value=value), local_fabric() as (client, state):
                state["records"][path] = value
                with self.assertRaises(ContractError):
                    publish(client)
                self.assertFalse(state["writes"])

    def test_denial_cannot_trigger_creation(self):
        with local_fabric() as (client, state):
            state["deny"] = LOOKUP
            with self.assertRaisesRegex(ContractError, "403"):
                publish(client)
            self.assertFalse(state["writes"])

    def test_path_and_account_are_checked_before_network_access(self):
        with local_fabric() as (client, state):
            for contract, name in [(CONTRACT, "../different"), ({**CONTRACT, "storageAccountName": "other/path"}, "data")]:
                with self.subTest(name=name), self.assertRaises(ContractError):
                    reconcile(client, contract, ITEM, CONNECTION, name, True)
            self.assertFalse(state["writes"])



class NetAppShortcutTests(unittest.TestCase):
    gateway = "00000000-0000-0000-0000-000000000055"
    endpoint = "https://objects.example.test"

    def configure(self, state):
        state["expected"] = {"name": "published_product", "path": "Files", "target": {"s3Compatible": {
            "location": self.endpoint, "bucket": "published-files", "subpath": "/", "connectionId": CONNECTION}}}
        connection = state["records"]["/v1/connections/" + CONNECTION]
        connection.update(connectivityType="OnPremisesGateway", gatewayId=self.gateway,
                          connectionDetails={"path": self.endpoint + "/"})
        return {"kind": "netappS3", "workspaceId": WORKSPACE, "gatewayId": self.gateway,
                "endpoint": self.endpoint, "bucket": "published-files"}

    def test_gateway_shortcut_create_and_repeat(self):
        with local_fabric() as (client, state):
            contract = self.configure(state)
            def invoke(apply):
                return reconcile(client, contract, ITEM, CONNECTION, "published_product", apply)
            self.assertIn(self.endpoint + "/published-files", invoke(False))
            self.assertEqual(state["writes"], [])
            self.assertEqual(invoke(True), "Created")
            self.assertEqual(invoke(True), "Already configured")
            self.assertEqual(state["writes"], [{"name": "published_product", "path": "Files", "target": {
                "s3Compatible": {"location": self.endpoint, "bucket": "published-files", "subpath": "/", "connectionId": CONNECTION}}}])

    def test_drift_and_connection_checks_do_not_overwrite(self):
        with local_fabric() as (client, state):
            contract = self.configure(state)
            connection = state["records"]["/v1/connections/" + CONNECTION]
            for change in ({"gatewayId": IDENTITY}, {"connectivityType": "VirtualNetworkGateway"},
                           {"connectionDetails": {"path": self.endpoint + "/another"}}):
                with self.subTest(change=change):
                    self.configure(state)
                    connection.update(change)
                    with self.assertRaises(ContractError):
                        reconcile(client, contract, ITEM, CONNECTION, "published_product", True)
            self.configure(state)
            state["records"][LOOKUP] = EXPECTED
            with self.assertRaisesRegex(ContractError, "occupies"):
                reconcile(client, contract, ITEM, CONNECTION, "published_product", True)
            self.assertEqual(state["writes"], [])

    def test_concurrent_creation_and_invalid_endpoint(self):
        with local_fabric() as (client, state):
            contract = self.configure(state)
            state["conflict"] = True
            self.assertEqual(reconcile(client, contract, ITEM, CONNECTION, "published_product", True), "Already configured")
            for endpoint in ("http://objects.example.test", self.endpoint + "/bucket", self.endpoint + "@other.test"):
                with self.subTest(endpoint=endpoint), self.assertRaises(ContractError):
                    reconcile(client, {**contract, "endpoint": endpoint}, ITEM, CONNECTION, "published_product", True)
            self.assertEqual(len(state["writes"]), 1)


if __name__ == "__main__":
    unittest.main()
