"""Evaluate both resource graph and rejected federation using the Bicep CLI's local snapshot engine."""
import argparse
from collections import Counter
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
RG = f"/subscriptions/{SUB}/resourceGroups/rg-proof"


def main(cli):
    values = {
        "registryPrefix": "labfixture", "location": "eastus",
        "endpointSubnetId": RG + "/providers/Microsoft.Network/virtualNetworks/secure/subnets/registry",
        "registryDnsZoneId": RG + "/providers/Microsoft.Network/privateDnsZones/privatelink.azurecr.io",
        "workspaceId": RG + "/providers/Microsoft.OperationalInsights/workspaces/security",
        "kubeletPrincipalId": "00000000-0000-0000-0000-000000000006",
        "federation": {actor: {"issuer": "https://issuer.example.test", "subject": "sc://example/" + actor}
                       for actor in ("build", "promote")},
    }
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        arm = work / "main.json"
        subprocess.run([cli, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(arm)], check=True)
        param = work / "plan.bicepparam"
        def evaluate(inputs):
            param.write_text("using './main.json'\n" + "".join(f"param {k} = json('{json.dumps(v)}')\n" for k, v in inputs.items()))
            return subprocess.run([cli, "snapshot", str(param), "--mode", "overwrite", "--location", "eastus",
                                   "--resource-group", "rg-proof", "--subscription-id", SUB], capture_output=True, text=True)
        result = evaluate(values)
        assert not result.returncode, result.stderr
        resources = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
        def where(kind):
            return [r for r in resources if r["type"].lower() == kind.lower()]
        registries = where("Microsoft.ContainerRegistry/registries")
        assert {r["name"] for r in registries} == {"labfixturequarantine", "labfixtureapproved"}
        assert all(not r["properties"]["adminUserEnabled"] and r["properties"]["publicNetworkAccess"] == "Disabled" for r in registries)
        assert all(r["properties"]["roleAssignmentMode"] == "LegacyRegistryPermissions" and r["properties"]["networkRuleBypassOptions"] == "None" for r in registries)
        ends = where("Microsoft.Network/privateEndpoints")
        assert {r["properties"]["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"] for r in ends} == {r["id"] for r in registries}
        assert all(r["properties"]["subnet"]["id"] == values["endpointSubnetId"] for r in ends)
        zones = where("Microsoft.Network/privateEndpoints/privateDnsZoneGroups")
        assert len(zones) == 2 and all(z["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"] == values["registryDnsZoneId"] for z in zones)
        audit = where("Microsoft.Insights/diagnosticSettings")
        assert len(audit) == 2 and all({l["category"] for l in r["properties"]["logs"] if l["enabled"]} == {"ContainerRegistryLoginEvents", "ContainerRegistryRepositoryEvents"} for r in audit)
        grants = where("Microsoft.Authorization/roleAssignments")
        assert len(grants) == 4
        roles = Counter((r["id"].split("/registries/")[1].split("/")[0], r["properties"]["roleDefinitionId"].split("/")[-1]) for r in grants)
        pull, push = "7f951dda-4ed3-4680-a7ca-43fe172d538d", "8311e382-0749-4cb8-b61a-304f252e45ec"
        assert roles == Counter((reg["name"], role) for reg in registries for role in [pull, push])
        kubelet, = [r for r in grants if r["properties"]["principalId"] == values["kubeletPrincipalId"]]
        assert "/labfixtureapproved/" in kubelet["id"] and kubelet["properties"]["roleDefinitionId"].endswith(pull)
        credentials = where("Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials")
        assert {r["properties"]["subject"] for r in credentials} == {"sc://example/build", "sc://example/promote"}
        values["federation"]["promote"] = values["federation"]["build"]
        rejected = evaluate(values)
        assert rejected.returncode and "separate build and promotion" in rejected.stdout + rejected.stderr
    print("Verified two private audited registries, four scoped grants, two federated connections and rejected shared trust.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
