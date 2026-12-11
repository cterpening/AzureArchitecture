"""Evaluate the staged and enabled Automation, private access and expiry subscription."""
import argparse
import base64
import json
from pathlib import Path
import subprocess
import tempfile

BASE = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    profile = json.loads((BASE / "config.example.json").read_text())
    with tempfile.TemporaryDirectory() as td:
        directory = Path(td)
        for variant in ("bicep", "AVM_Bicep"):
            subprocess.run([cli, "build", str(BASE.parent / variant / "main.bicep"), "--outfile", str(directory / "main.json")], check=True)
            for enabled in (False, True):
                (directory / "profile.json").write_text(json.dumps({**profile, "activate": enabled}))
                params = directory / "renew.bicepparam"
                params.write_text("using './main.json'\nparam certificateLifecycle = loadJsonContent('./profile.json')\n"
                                  "param certificateExpiryWebhookUrl = 'https://automation.example.net/webhooks/local-test'\n")
                subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-cert",
                                "--subscription-id", "00000000-0000-0000-0000-000000000001",
                                "--tenant-id", "00000000-0000-0000-0000-000000000002", "--location", "eastus2"], check=True)
                snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
                assert not snap["diagnostics"], snap["diagnostics"]
                group = {}
                for resource in snap["predictedResources"]:
                    group.setdefault(resource["type"].lower(), []).append(resource)
                vault = group["microsoft.keyvault/vaults"][0]
                assert vault["properties"]["enablePurgeProtection"] and vault["properties"]["publicNetworkAccess"].lower() == "disabled"
                prefix = "microsoft.automation/automationaccounts"
                assert group[prefix][0]["identity"]["type"] == "SystemAssigned"
                assert group[prefix + "/schedules"][0]["properties"]["isEnabled"] == enabled
                assert group[prefix + "/jobschedules"][0]["properties"]["runOn"] == "certificate-workers"
                assets = {item["name"].split("/")[-1]: item["properties"]["value"] for item in group[prefix + "/variables"]}
                worker = base64.b64decode(json.loads(assets["certificate-lifecycle-worker"]))
                assert worker == (BASE / "renew.py").read_bytes()
                # The Azure-assigned vault URI remains a symbolic reference in an offline deployment.
                config_expression = assets["certificate-lifecycle-config"]
                assert "vaultUri" in config_expression and "portal.example.net" in config_expression
                assert vault["id"].lower() in config_expression.lower()
                assert group[prefix + "/runbooks"][0]["properties"]["publishContentLink"]["contentHash"]["value"] == profile["launcherSha256"]
                events = group.get("microsoft.eventgrid/eventsubscriptions", [])
                assert len(events) == int(enabled)
                if enabled:
                    assert events[0]["properties"]["filter"]["includedEventTypes"] == ["Microsoft.KeyVault.CertificateNearExpiry"]
                    assert events[0]["properties"]["filter"]["advancedFilters"][0]["values"] == ["portal-tls"]
                assert group["microsoft.network/privateendpoints"][0]["properties"]["privateLinkServiceConnections"][0]["properties"]["groupIds"] == ["vault"]
                print(f"{variant} active={enabled}: private vault, hybrid schedule, protected assets and expiry event passed")


if __name__ == "__main__":
    main()
