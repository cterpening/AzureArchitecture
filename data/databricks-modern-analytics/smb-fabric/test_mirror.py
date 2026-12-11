"""Exercise Fabric's create, LRO, pagination, exact-definition and sync contracts."""
import base64
import json
from pathlib import Path
import unittest
from unittest.mock import Mock
from mirror import provision, report, specification

WS = "00000000-0000-0000-0000-000000000011"
ITEM = WS[:-2]+"55"
CONTRACT = {"workspaceId":WS, "catalogName":"smb_retail", "databricksWorkspaceConnectionId":WS[:-2]+"33",
            "storageConnectionId":WS[:-2]+"44"}
NAME = "SMBChannelSales"
HOST = "abc.datawarehouse.fabric.microsoft.com"


class CatalogApi:
    def __init__(self):
        self.item = None
        self.definition = None
        self.sync = 0
        self.creates = 0

    def request(self, method, path, body=None):
        root = f"workspaces/{WS}"
        catalog = root + "/mirroredAzureDatabricksCatalogs"
        if method == "GET" and path == root + "/items":
            return 200, {"value":[],"continuationToken":"another page"}, {}
        if method == "GET" and path == root + "/items?continuationToken=another+page":
            return 200, {"value":[self.item] if self.item else []}, {}
        if method == "POST" and path == catalog:
            self.creates += 1
            self.definition = body["definition"]
            self.item = dict(workspaceId=WS,id=ITEM,type="MirroredAzureDatabricksCatalog",displayName=body["displayName"])
            return 202, {}, {"x-ms-operation-id":ITEM}
        if method == "GET" and path == f"operations/{ITEM}":
            return 200, {"status":"Succeeded"}, {}
        if method == "POST" and path == catalog + f"/{ITEM}/getDefinition":
            return 200, {"definition":self.definition}, {}
        if method == "GET" and path == catalog + f"/{ITEM}":
            self.sync += 1
            props = {"syncDetails":{"status":"Success" if self.sync > 1 else "InProgress"},
                     "sqlEndpointProperties":{"connectionString":HOST}}
            return 200, {**self.item, "properties":props}, {}
        raise AssertionError((method,path))


class InteropTest(unittest.TestCase):
    def test_sync_and_rerun(self):
        api = CatalogApi()
        for _ in range(2):
            self.assertEqual(provision(CONTRACT, NAME, True, api.request, lambda _:None), HOST)
        self.assertEqual(api.creates,1)
        part, = api.definition["parts"]
        spec = json.loads(base64.b64decode(part["payload"]))
        self.assertEqual(spec["mirroringMode"], "Partial")
        schema, = spec["mirrorConfiguration"]["schemas"]
        self.assertEqual(schema, {"name":"reporting","mirroringMode":"Partial",
                                  "tables":[{"name":"daily_channel_sales","mirroringMode":"Full"}]})
        broadened = {**spec, "mirroringMode":"Full"}
        part["payload"] = base64.b64encode(json.dumps(broadened).encode()).decode()
        with self.assertRaisesRegex(ValueError,"selective"):
            provision(CONTRACT, NAME, True, api.request, lambda _:None)

    def test_reconcile(self):
        expected = json.loads((Path(__file__).parent / "fixtures" / "expected.json").read_text())
        columns = [("business_day","date"), ("channel","varchar"), ("order_count","bigint"), ("net_cents","bigint")]
        conn = Mock()
        cur = conn.cursor.return_value
        cur.fetchall.side_effect = [columns, expected, columns, [["shop",1,10]], columns[:-1]]
        self.assertEqual(report(conn, expected), expected)
        with self.assertRaisesRegex(ValueError,"totals"):
            report(conn, expected)
        with self.assertRaisesRegex(ValueError,"schema"):
            report(conn, expected)

    def test_documented_schema(self):
        self.assertEqual(specification(CONTRACT)["storageConnectionId"], CONTRACT["storageConnectionId"])


if __name__ == "__main__":
    unittest.main()
