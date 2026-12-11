import unittest
from warehouse_item import ensure


class WarehouseItemTests(unittest.TestCase):
    ws = "00000000-0000-0000-0000-000000000011"
    ident = "00000000-0000-0000-0000-000000000022"
    item = "00000000-0000-0000-0000-000000000033"

    def run_item(self, responses, create=True):
        calls = []
        def request(method, path, body=None):
            calls.append((method, path, body))
            return responses.pop(0)
        endpoint = ensure({"workspaceId": self.ws, "identityPrincipalId": self.ident}, "RetailDW", create, request, lambda n: None)
        self.assertEqual(endpoint, "warehouse-example.datawarehouse.fabric.microsoft.com")
        self.assertFalse(responses)
        return calls

    def workspace(self):
        return (200, {"id": self.ws, "workspaceIdentity": {"servicePrincipalId": self.ident}}, {})

    def ready(self):
        return (200, {"id": self.item, "workspaceId": self.ws, "type": "Warehouse", "displayName": "RetailDW",
                      "properties": {"connectionString": "warehouse-example.datawarehouse.fabric.microsoft.com"}}, {})

    def test_async_creation_and_repeat(self):
        empty = (200, {"value": []}, {})
        record = self.ready()
        listed = (200, {"value": [record[1]]}, {})
        calls = self.run_item([self.workspace(), empty, (202, {}, {"x-ms-operation-id": self.item}),
                               (200, {"status": "Running"}, {}), (200, {"status": "Succeeded"}, {}), listed, record])
        self.assertEqual([c for c in calls if c[0] == "POST"], [("POST", f"workspaces/{self.ws}/warehouses", {"displayName":"RetailDW"})])
        calls = self.run_item([self.workspace(), (200, {"value": [], "continuationToken": "more+results"}, {}), listed, record])
        self.assertTrue(any("more%2Bresults" in c[1] for c in calls))
        self.assertTrue(all(c[0] == "GET" for c in calls))

    def test_wrong_workspace_identity(self):
        with self.assertRaisesRegex(ValueError, "identity"):
            self.run_item([(200, {"id": self.ws, "workspaceIdentity":{"servicePrincipalId":self.item}}, {})])

    def test_name_collision(self):
        with self.assertRaisesRegex(ValueError, "occupies"):
            self.run_item([self.workspace(), (200, {"value":[{"type":"Lakehouse", "displayName":"RetailDW"}]}, {})])

    def test_cross_workspace_item(self):
        bad = self.ready()[1]
        bad["workspaceId"] = self.ident
        with self.assertRaisesRegex(ValueError, "differs"):
            self.run_item([self.workspace(), (200, {"value":[bad]}, {}), (200,bad,{})])

    def test_endpoint_validation(self):
        bad = self.ready()[1]
        bad["properties"]["connectionString"] = "warehouse.example.org"
        with self.assertRaisesRegex(ValueError, "endpoint"):
            self.run_item([self.workspace(), (200, {"value":[bad]}, {}), (200,bad,{})])


if __name__ == "__main__":
    unittest.main()
