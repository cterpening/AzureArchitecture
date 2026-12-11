import hashlib
import unittest
from make_job import build


class JobTests(unittest.TestCase):
    def test_identity_task_hash_and_stable_control(self):
        identity = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/ledger"
        contract = {"pool": "pool-one", "identity_id": identity, "client_id": "00000000-0000-0000-0000-000000000002",
                    "input_url": "https://example.blob.core.windows.net/ledger-input",
                    "control_url": "https://example.blob.core.windows.net/ledger-control"}
        job, task, name = build(contract, "close-01", "day 01/input.fb", b"code")
        self.assertEqual(job, {"id": "ledger-close-01", "poolInfo": {"poolId": "pool-one"}})
        self.assertEqual(name, f"code/{hashlib.sha256(b'code').hexdigest()}/reconcile.py")
        self.assertEqual(task["resourceFiles"][0]["identityReference"], {"resourceId": identity})
        env = {e["name"]: e["value"] for e in task["environmentSettings"]}
        self.assertTrue(env["LEDGER_SOURCE"].endswith("day%2001/input.fb"))
        self.assertTrue(env["LEDGER_CONTROL"].endswith("/ledger-control/ledger-close-01.json"))
        self.assertEqual(task["constraints"]["maxTaskRetryCount"], 2)
        self.assertIn("sha256sum -c -", task["commandLine"])
        for bad in ("../input", "/input", ""):
            with self.assertRaises(ValueError):
                build(contract, "b", bad, b"code")


if __name__ == "__main__":
    unittest.main()
