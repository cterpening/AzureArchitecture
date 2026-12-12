import json
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HELPERS = ROOT.parents[3] / "scripts/avm-bicep-batches"
sys.path.insert(0, str(HELPERS))
snapshot = runpy.run_path(str(HELPERS / "check.py"))["snapshot"]
TENANT = "22222222-2222-2222-2222-222222222222"
CLI = os.environ.get("BICEP_CLI", "bicep")


def main():
    with tempfile.TemporaryDirectory() as folder:
        arm = Path(folder, "site.json")
        subprocess.run([CLI, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(arm)], check=True)
        assert sorted(json.loads(arm.read_text(encoding="utf-8-sig"))["outputs"]["pilot"]["value"]) == sorted(
            ["tenant", "subscription", "resourceGroup", "containerId", "blobUrl", "ownerGroup", "appId", "appPrincipal", "endpoint"])
        for hosted in (True, False):
            params = {"siteName": "tilotexample", "expectedTenant": TENANT, "ownerGroupId": "33333333-3333-3333-3333-333333333333",
                      "workspaceId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.OperationalInsights/workspaces/mon",
                      "operatorCidr": "192.0.2.2/32", "hostWorkload": hosted, "owner": "pilot-team", "costCenter": "fixture"}
            snap = snapshot(CLI, arm, params, f"shape-{hosted}", tenant_id=TENANT)
            resources = snap["predictedResources"]
            account, = [r for r in resources if r["type"] == "Microsoft.Storage/storageAccounts"]
            assert account["properties"]["allowSharedKeyAccess"] is False and account["properties"]["allowBlobPublicAccess"] is False
            sites = [r for r in resources if r["type"] == "Microsoft.Web/sites"]
            assert len(sites) == int(hosted)
            grants = [r["properties"] for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"]
            assert len(grants) == 1 + int(hosted)
            assert any(g["principalId"] == params["ownerGroupId"] and g["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe") for g in grants)
            if hosted:
                assert sites[0]["properties"]["httpsOnly"] and sites[0]["identity"]["type"] == "SystemAssigned"
                assert sites[0]["properties"]["siteConfig"]["ipSecurityRestrictionsDefaultAction"] == "Deny"
                assert any(g["roleDefinitionId"].endswith("2a2b9908-6ea1-4ae2-8e65-a410df84e7d1") for g in grants)
                policies = [r for r in resources if r["type"] == "Microsoft.Web/sites/basicPublishingCredentialsPolicies"]
                assert len(policies) == 2 and all(not r["properties"]["allow"] for r in policies)
        print("Verified hosted-workload and sidecar Bicep deployments.")


if __name__ == "__main__":
    main()
