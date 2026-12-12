"""Run Bicep's deployment snapshot using only local workload and hub parameters."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLI = "bicep"


def snapshot(before="", after="", extra=""):
    with tempfile.TemporaryDirectory() as scratch:
        folder = Path(scratch)
        shutil.copyfile(ROOT / "main.bicep", folder / "main.bicep")
        source = (ROOT / "main.bicepparam").read_text(encoding="utf-8")
        if before:
            assert source.count(before) == 1, before
            source = source.replace(before, after)
        params = folder / "main.bicepparam"
        params.write_text(source + "\n" + extra, encoding="utf-8")
        command = [CLI, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus",
                   "--subscription-id", "00000000-0000-0000-0000-000000000001", "--resource-group", "rg-ai"]
        check = subprocess.run(command, capture_output=True, text=True)
        if check.returncode:
            raise ValueError(check.stderr)
        result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        if result["diagnostics"]:
            raise ValueError(result["diagnostics"])
        return result["predictedResources"]


class Deployment(unittest.TestCase):
    def test_application_scoped_roles_and_private_network(self):
        rows = snapshot()
        by_type = {r["type"]: r for r in rows}
        app = by_type["Microsoft.CognitiveServices/accounts/projects/applications"]
        version = by_type["Microsoft.CognitiveServices/accounts/projects/applications/agentDeployments"]
        self.assertEqual(app["properties"]["authorizationPolicy"], {"type": "Default"})
        self.assertEqual(version["id"], app["id"] + "/agentDeployments/production")
        self.assertEqual(version["properties"]["agents"], [{"agentName": "inventory", "agentVersion": "3"}])
        self.assertEqual(version["properties"]["protocols"], [{"protocol": "Responses", "version": "1.0"}])
        web = by_type["Microsoft.Web/sites"]
        identity = by_type["Microsoft.ManagedIdentity/userAssignedIdentities"]["id"]
        self.assertEqual(list(web["identity"]["userAssignedIdentities"]), [identity])
        webprops = web["properties"]
        config = webprops["siteConfig"]
        settings = {p["name"]: p["value"] for p in config["appSettings"]}
        self.assertIn(identity, settings["AZURE_CLIENT_ID"])
        self.assertEqual(settings["AZURE_CLIENT_ID"], config["acrUserManagedIdentityID"])
        self.assertEqual(settings["FOUNDRY_APPLICATION"], "https://foundry.services.ai.azure.com/api/projects/workload/applications/chat/protocols/openai")
        self.assertIn("loginServer", config["linuxFxVersion"])
        self.assertIn("/landing-chat@", config["linuxFxVersion"])
        self.assertEqual(webprops["publicNetworkAccess"], "Disabled")
        self.assertTrue(by_type["Microsoft.Web/sites/config"]["properties"]["globalValidation"]["requireAuthentication"])
        self.assertEqual(webprops["keyVaultReferenceIdentity"], identity)
        self.assertTrue(webprops["virtualNetworkSubnetId"].endswith("/subnets/integration"))
        self.assertEqual(webprops["outboundVnetRouting"], {"applicationTraffic": True, "imagePullTraffic": True})
        roles = [r for r in rows if r["type"] == "Microsoft.Authorization/roleAssignments"]
        self.assertEqual(len(roles), 3)
        expected = {"53ca6127-db72-4b80-b1b0-d745d6d5456d": app["id"],
                    "7f951dda-4ed3-4680-a7ca-43fe172d538d": "/registries/chatregistry",
                    "4633458b-17de-408a-b874-0445c86b69e6": "/vaults/chatvault/secrets/easy-login"}
        for role in roles:
            definition = role["properties"]["roleDefinitionId"].split("/")[-1]
            self.assertTrue(role["id"].split("/providers/Microsoft.Authorization")[0].endswith(expected.pop(definition)))
            self.assertIn(identity, role["properties"]["principalId"])
        self.assertFalse(expected)
        groups = set()
        for r in rows:
            if r["type"] == "Microsoft.Network/privateEndpoints":
                self.assertTrue(r["properties"]["subnet"]["id"].endswith("/subnets/endpoints"))
                connection, = r["properties"]["privateLinkServiceConnections"]
                groups.update(connection["properties"]["groupIds"])
        self.assertEqual(groups, {"account", "sites"})
        zones = [z["properties"]["privateDnsZoneId"] for r in rows if r["type"].endswith("/privateDnsZoneGroups")
                 for z in r["properties"]["privateDnsZoneConfigs"]]
        self.assertEqual(len(zones), 4)
        self.assertTrue(all("/00000000-0000-0000-0000-000000000009/resourceGroups/hub/" in z for z in zones))
        self.assertFalse(any(r["type"] == "Microsoft.Network/privateDnsZones" for r in rows))
        logs = by_type["Microsoft.Insights/diagnosticSettings"]
        self.assertTrue(logs["id"].startswith(web["id"] + "/"))
        self.assertEqual({x["category"] for x in logs["properties"]["logs"]}, {"AppServiceHTTPLogs", "AppServiceConsoleLogs"})

    def test_reject_invalid_inputs(self):
        for old, new, error in [
            ("sha256:" + "a" * 64, "latest", "SHA-256"),
            ("agent_version: '3'", "agent_version: 'latest'", "numbered prompt-agent"),
            ("/subnets/endpoints", "/subnets/integration", "Separate integration"),
            ("privatelink.services.ai.azure.com", "privatelink.example.invalid", "central Azure private DNS")]:
            with self.subTest(old=old), self.assertRaisesRegex(ValueError, error):
                snapshot(old, new)

    def test_existing_foundry_endpoint(self):
        rows = snapshot(extra="param createFoundryEndpoint = false")
        endpoints = [r for r in rows if r["type"] == "Microsoft.Network/privateEndpoints"]
        self.assertEqual([r["name"] for r in endpoints], ["chat-lz-fixture-sites-pe"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    CLI = parser.parse_args().bicep
    unittest.main(argv=[__file__])
