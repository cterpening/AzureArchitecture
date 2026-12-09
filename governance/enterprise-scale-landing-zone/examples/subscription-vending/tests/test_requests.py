import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import request


class RequestTests(unittest.TestCase):
    def test_repository_audit_uses_the_normalized_adoption_example(self):
        rendered = subprocess.check_output([
            sys.executable, str(ROOT / "request.py"), "--catalog", str(ROOT / "fixtures/approved"),
            "--policy", str(ROOT / "platform-policy.json"), "--request", "app-test", "--format", "terraform",
        ], text=True)
        self.assertEqual(json.loads(rendered), request.read_json(ROOT / "terraform/tests/audit.tfvars.json"))

    def setUp(self):
        self.policy = request.read_json(ROOT / "platform-policy.json")
        self.fixtures = ROOT / "fixtures/approved"
        self.adopt = request.read_json(self.fixtures / "app-test.json")
        self.create = request.read_json(self.fixtures / "app-prod.json")

    def test_normalized_formats(self):
        for item in (self.adopt, self.create):
            args = [sys.executable, str(ROOT / "request.py"), "--catalog", str(self.fixtures),
                    "--policy", str(ROOT / "platform-policy.json"), "--request", item["requestId"]]
            tf = json.loads(subprocess.check_output(args + ["--format", "terraform"]))["request"]
            arm = json.loads(subprocess.check_output(args + ["--format", "bicep"]))["parameters"]["request"]["value"]
            self.assertEqual(tf, arm)
            self.assertEqual(tf["budgetStart"], item["budgetStart"] + "T00:00:00Z")
            self.assertEqual(tf["tags"]["ApprovalRef"], item["approvalRef"])
            self.assertTrue(bool(tf["billingScope"]) ^ bool(tf["subscriptionId"]))
        mixed = request.normalize(dict(self.adopt, alias=" App-TEST ", requestId=" App-Test "), self.policy)
        self.assertEqual(mixed["requestId"], mixed["alias"])

    def test_invalid_requests(self):
        cases = [
            (self.adopt, {"status": "submitted"}), (self.adopt, {"costCenter": ""}),
            (self.adopt, {"billingScope": self.create["billingScope"]}),
            (self.create, {"subscriptionId": self.adopt["subscriptionId"]}),
            (self.create, {"billingScope": self.create["billingScope"] + "9"}),
            (self.adopt, {"managementGroup": "tenant-root"}), (self.adopt, {"budgetAmount": True}),
            (self.create, {"budgetStart": "2026-12-15"}), (self.adopt, {"budgetAmount": 0}),
            (self.adopt, {"appGroupId": "invalid"}), (self.adopt, {"budgetEmail": "invalid"}),
            (self.create, {"requestedRole": "Owner"}),
        ]
        for item, edit in cases:
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                request.normalize(dict(item, **edit), self.policy)
        with self.assertRaisesRegex(ValueError, "Duplicate JSON field"):
            request.load_catalog([(Path("app-test.json"), '{"mode":"adopt","mode":"create"}')], self.policy)

    def test_catalog_conflicts(self):
        for edit, expected in [({"alias": "APP-TEST"}, "Duplicate alias"), ({}, "subscription ID")]:
            other = dict(self.adopt, requestId="app-two", alias="app-two")
            other.update(edit)
            with self.subTest(edit=edit), self.assertRaisesRegex(ValueError, expected):
                request.load_catalog([(Path("app-test.json"), json.dumps(self.adopt)),
                                      (Path("app-two.json"), json.dumps(other))], self.policy)

    def test_previous_approved_commit(self):
        with tempfile.TemporaryDirectory() as tmp:
            repo = Path(tmp)
            git = ["git", "-C", str(repo)]
            subprocess.run(git + ["init", "--quiet"], check=True)
            catalog = repo / "approved"
            catalog.mkdir()
            file = catalog / "app-test.json"
            file.write_text(json.dumps(self.adopt))
            subprocess.run(git + ["add", "approved"], check=True)
            subprocess.run(git + ["-c", "user.name=Fixture", "-c", "user.email=fixture@example.org",
                                  "commit", "--quiet", "-m", "Initial approved request"], check=True)
            rev = subprocess.check_output(git + ["rev-parse", "HEAD"], text=True).strip()
            baseline = request.load_catalog(request.previous_entries(catalog, rev), self.policy)
            self.assertEqual(request.changes(baseline, baseline), [])
            with self.assertRaisesRegex(ValueError, "was removed"):
                request.changes({}, baseline)
            for key, value in (("alias", "another"), ("appGroupId", self.adopt["subscriptionId"]),
                               ("location", "westus"), ("subscriptionId", self.adopt["appGroupId"])):
                file.write_text(json.dumps(dict(self.adopt, **{key: value})))
                with self.subTest(key=key), self.assertRaisesRegex(ValueError, "binding changed"):
                    request.changes(request.load_catalog(request.current_entries(catalog), self.policy), baseline)
            file.write_text(json.dumps(dict(self.adopt, budgetAmount=1000)))
            (catalog / "app-prod.json").write_text(json.dumps(self.create))
            self.assertEqual(request.changes(request.load_catalog(request.current_entries(catalog), self.policy),
                                             baseline), ["app-prod", "app-test"])


if __name__ == "__main__":
    unittest.main()
