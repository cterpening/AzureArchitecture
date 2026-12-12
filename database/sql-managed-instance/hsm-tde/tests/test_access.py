import base64
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from hsm_access import ROLE, check_key, check_pool, has_grant, run


class HSM(unittest.TestCase):
    def setUp(self):
        self.s = json.loads((ROOT / "terraform/example.tfvars.json").read_text())["settings"]
        self.pool = {"name": self.s["hsm"], "properties": {"enablePurgeProtection": True, "enableSoftDelete": True,
                      "provisioningState": "Succeeded", "publicNetworkAccess": "Disabled"}}
        self.regions = [{"name": r["location"], "provisioningState": "Succeeded"} for r in [self.s["primary"], self.s["secondary"]]]
        self.principals = {"primary": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "secondary": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"}
        self.modulus = base64.urlsafe_b64encode(bytes([128]) + bytes(255)).decode().rstrip("=")

    def key(self, uri):
        return {"key": {"kid": uri, "kty": "RSA-HSM", "n": self.modulus, "keyOps": ["wrapKey", "unwrapKey"]},
                "attributes": {"enabled": True}}

    def test_grants_scope_and_repeat(self):
        records = []
        def cli(*args):
            if args[:2] == ("account", "show"):
                return {"id": "00000000-0000-0000-0000-000000000001"}
            if args[:2] == ("resource", "show"):
                return self.pool
            if args[1:3] == ("region", "list"):
                return self.regions
            if args[1:3] == ("key", "show"):
                return self.key(args[-1])
            if args[:2] == ("identity", "show"):
                site, = [s for s in self.principals if self.s[s]["name"] + "-tde" == args[-1]]
                return {"principalId": self.principals[site]}
            if args[1:4] == ("role", "assignment", "list"):
                return records
            if args[1:4] == ("role", "assignment", "create"):
                records.append({"scope": args[args.index("--scope") + 1], "principalId": args[args.index("--assignee-object-id") + 1],
                                "roleDefinitionId": args[args.index("--role") + 1]})
                return records[-1]
            self.fail(args)
        with self.assertRaisesRegex(ValueError, "lacks"):
            run(self.s, cli=cli)
        self.assertEqual(run(self.s, grant=True, cli=cli), self.principals)
        self.assertEqual(run(self.s, grant=True, cli=cli), self.principals)
        self.assertEqual(run(self.s, cli=cli), self.principals)
        self.assertEqual(len(records), 2)
        self.assertTrue(all(r["scope"] == "/keys/sql-tde" and r["roleDefinitionId"] == ROLE for r in records))
        self.assertFalse(has_grant(records, self.principals["primary"], "/keys/other"))

    def test_reject_incomplete_pool_or_inappropriate_key(self):
        check_pool(self.s, self.pool, self.regions)
        self.regions[1]["provisioningState"] = "Provisioning"
        with self.assertRaisesRegex(ValueError, "replica"):
            check_pool(self.s, self.pool, self.regions)
        self.pool["properties"]["publicNetworkAccess"] = "Enabled"
        with self.assertRaisesRegex(ValueError, "private"):
            check_pool(self.s, self.pool, self.regions)
        uri = "https://contosodrhsm.managedhsm.azure.net/keys/sql-tde/" + "1" * 32
        for invalid in [{"kty": "RSA"}, {"keyOps": ["wrapKey"]}, {"kid": uri.replace("contoso", "other")}, {"n": "AQAB"}]:
            with self.subTest(invalid=invalid), self.assertRaisesRegex(ValueError, "RSA-HSM"):
                key = self.key(uri)
                key["key"].update(invalid)
                check_key(uri, key)


if __name__ == "__main__":
    unittest.main()
