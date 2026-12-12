"""Snapshot both release stages, negative settings and ARM sequencing."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def snapshot(release=False, change=None):
    with tempfile.TemporaryDirectory() as scratch:
        folder = Path(scratch)
        for f in ROOT.glob("*.bicep"):
            shutil.copyfile(f, folder / f.name)
        params = folder / "main.bicepparam"
        text = (ROOT / params.name).read_text(encoding="utf-8")
        if change:
            assert text.count(change[0]) == 1, change[0]
            text = text.replace(*change)
        params.write_text(text + "\nparam release = " + str(release).lower(), encoding="utf-8")
        result = subprocess.run([CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2", "--resource-group",
                                 "sql-dr", "--subscription-id", "00000000-0000-0000-0000-000000000001"], capture_output=True, text=True)
        if result.returncode:
            raise ValueError(result.stderr)
        response = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if response["diagnostics"]:
            raise ValueError(response["diagnostics"])
        return response["predictedResources"]


class Deployment(unittest.TestCase):
    def test_stages_and_rotation(self):
        base = snapshot()
        self.assertFalse(any(r["type"].startswith("Microsoft.Sql/") for r in base))
        self.assertEqual(sum(r["type"] == "Microsoft.ManagedIdentity/userAssignedIdentities" for r in base), 2)
        self.assertEqual(sum(r["type"] == "Microsoft.Network/privateEndpoints" for r in base), 2)
        zones = [r["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"] for r in base
                 if r["type"].endswith("/privateDnsZoneGroups")]
        self.assertEqual(len(set(zones)), 2)
        self.assertTrue(all(z.endswith("/privatelink.managedhsm.azure.net") for z in zones))
        audit, = [r for r in base if r["type"] == "Microsoft.Insights/diagnosticSettings"]
        self.assertIn("/resourceGroups/hsm-rg/", audit["id"])
        self.assertEqual(audit["properties"]["logs"], [{"category": "AuditEvent", "enabled": True}])
        released = snapshot(True)
        instances = {r["name"]: r for r in released if r["type"] == "Microsoft.Sql/managedInstances"}
        self.assertEqual(set(instances), {"contosotdeeast", "contosotdewest"})
        self.assertEqual(instances["contosotdewest"]["properties"]["dnsZonePartner"], instances["contosotdeeast"]["id"])
        for sql in instances.values():
            props = sql["properties"]
            self.assertTrue(props["zoneRedundant"] and props["administrators"]["azureADOnlyAuthentication"])
            self.assertFalse(props["publicDataEndpointEnabled"])
            self.assertEqual(list(sql["identity"]["userAssignedIdentities"]), [props["primaryUserAssignedIdentityId"]])
            self.assertTrue(props["keyId"].endswith("/" + "2" * 32))
        keys = [r for r in released if r["type"] == "Microsoft.Sql/managedInstances/keys"]
        self.assertEqual(len(keys), 4)
        self.assertEqual({r["properties"]["uri"].rsplit("/", 1)[-1] for r in keys}, {"1" * 32, "2" * 32})
        protectors = [r for r in released if r["type"].endswith("/encryptionProtector")]
        self.assertEqual(len(protectors), 2)
        self.assertTrue(all(r["properties"]["serverKeyName"] == "contosodrhsm_sql-tde_" + "2" * 32 for r in protectors))
        group, = [r for r in released if r["type"].endswith("/instanceFailoverGroups")]
        self.assertEqual(group["properties"]["readWriteEndpoint"]["failoverPolicy"], "Manual")
        pair, = group["properties"]["managedInstancePairs"]
        self.assertEqual(set(pair.values()), {i["id"] for i in instances.values()})

    def test_release_dependency_order(self):
        template = json.loads(subprocess.check_output([CLI, "build", str(ROOT / "main.bicep"), "--stdout"], encoding="utf-8-sig"))
        resources = template["resources"]
        self.assertIn("primary", resources["secondary"]["dependsOn"])
        self.assertEqual(set(resources["registrations"]["dependsOn"]), {"primary", "secondary"})
        self.assertEqual(resources["protectors"]["dependsOn"], ["registrations"])
        self.assertEqual(resources["failover"]["dependsOn"], ["protectors"])

    def test_reject_invalid_profiles(self):
        for before, after in [("location: 'westus2'", "location: 'eastus2'"),
                              ("/private-dns-west/", "/private-dns-east/"),
                              ("bootstrap_version: '" + "1" * 32, "bootstrap_version: '" + "a" * 32)]:
            with self.subTest(change=before), self.assertRaisesRegex(ValueError, "retain the bootstrap"):
                snapshot(change=(before, after))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    CLI = parser.parse_args().bicep
    unittest.main(argv=[__file__])
