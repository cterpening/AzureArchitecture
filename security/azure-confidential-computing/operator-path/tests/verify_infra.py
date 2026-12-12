"""Check the compiled operator module, parent deployment and default guest profile."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT.parents[1] / "scripts"
sys.path.insert(0, str(SCRIPTS / "avm-bicep-batches"))
from check import build, snapshot, make_compute_snapshot_readable


def run(cli, variant):
    module = json.loads(
        subprocess.check_output(
            [cli, "build", str(ROOT / "operator-path/access.bicep"), "--stdout"],
            text=True,
        )
    )
    assert module == json.loads((ROOT / "operator-path/access.json").read_text())
    with tempfile.TemporaryDirectory() as folder:
        parent = Path(folder) / "parent.json"
        build(cli, ROOT / variant / "main.bicep", parent)
        parent = make_compute_snapshot_readable(parent)
        default = snapshot(
            cli, parent, {"adminPassword": "Mock-Test-Only-123!"}, "default"
        )["predictedResources"]
        assert not any(
            r["type"].endswith(("bastionHosts", "networkSecurityGroups"))
            for r in default
        )
        params = {
            "adminPassword": "",
            "operatorAccess": {
                "groupId": "00000000-0000-0000-0000-000000000002",
                "workspaceId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ops/providers/Microsoft.OperationalInsights/workspaces/pilot",
                "bootstrapPublicKey": (SCRIPTS / "fixtures/terraform-test.pub")
                .read_text()
                .strip(),
            },
        }
        rows = snapshot(cli, parent, params, "operator")["predictedResources"]

        def one(suffix):
            (row,) = [
                r for r in rows if r["type"].lower().endswith("/" + suffix.lower())
            ]
            return row

        vm = one("virtualMachines")
        os = vm["properties"]["osProfile"]
        assert os["linuxConfiguration"]["disablePasswordAuthentication"]
        if variant == "AVM_Bicep":
            # Snapshot preserves references to secure parameters. Verify the caller binds
            # the supplied empty value and the key binding rejects a nonempty value.
            compiled = json.loads(parent.read_text(encoding="utf-8-sig"))["resources"]
            resources = compiled.values() if isinstance(compiled, dict) else compiled
            (module_params,) = [
                r["properties"]["parameters"]
                for r in resources
                if "adminPassword" in r.get("properties", {}).get("parameters", {})
            ]
            assert module_params["adminPassword"] == {"value": "[parameters('adminPassword')]"}
            profile_keys = json.dumps(module_params["publicKeys"])
            assert (
                "empty(parameters('adminPassword'))" in profile_keys
                and "fail(" in profile_keys
                and "bootstrapPublicKey" in profile_keys
            )
            assert os.get("adminPassword") in (
                None,
                "",
                "[parameters('adminPassword')]",
            )
        else:
            assert not os.get("adminPassword")
        assert (
            len(os["linuxConfiguration"]["ssh"]["publicKeys"]) == 1
            and vm["identity"]["type"] == "SystemAssigned"
        )
        nic = one("networkInterfaces")["properties"]
        assert nic["networkSecurityGroup"]["id"].endswith(
            "/nsg-operator-dev"
        ) and not nic["ipConfigurations"][0]["properties"].get("publicIPAddress")
        acl = sorted(
            (
                r["properties"]
                for r in one("networkSecurityGroups")["properties"]["securityRules"]
            ),
            key=lambda r: r["priority"],
        )
        assert [
            (r["sourceAddressPrefix"], r["destinationPortRange"], r["access"])
            for r in acl
        ] == [("10.0.2.0/26", "22", "Allow"), ("*", "*", "Deny")]
        assert any(
            s["name"] == "AzureBastionSubnet"
            and s["properties"]["addressPrefix"] == "10.0.2.0/26"
            for s in one("virtualNetworks")["properties"]["subnets"]
        )
        assert one("bastionHosts")["properties"]["enableTunneling"]
        rbac = [r for r in rows if r["type"].endswith("/roleAssignments")]
        assert len(rbac) == 4 and {r["properties"]["principalId"] for r in rbac} == {
            params["operatorAccess"]["groupId"]
        }
        assert (
            sum(
                r["properties"]["roleDefinitionId"].endswith(
                    "fb879df8-f326-4884-b1cf-06f3ad86be52"
                )
                for r in rbac
            )
            == 1
        )
        ext = {
            r["properties"]["type"]
            for r in rows
            if r["type"].lower().endswith("virtualmachines/extensions")
        }
        assert ext == {"AADSSHLoginForLinux", "AzureMonitorLinuxAgent"}
        rule = one("dataCollectionRules")["properties"]
        assert (
            rule["dataSources"]["syslog"][0]["facilityNames"] == ["auth", "authpriv"]
            and rule["destinations"]["logAnalytics"][0]["workspaceResourceId"]
            == params["operatorAccess"]["workspaceId"]
        )
        assert one("dataCollectionRuleAssociations")["properties"][
            "dataCollectionRuleId"
        ].endswith("/dcr-vm-sgx-dev-ssh")
        assert one("diagnosticSettings")["properties"]["logs"] == [
            {"category": "BastionAuditLogs", "enabled": True}
        ]
        print(
            "Default and operator deployments passed. The Terraform module matches the Bicep source."
        )


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--bicep", default="bicep")
    cli = p.parse_args().bicep
    for variant in ("bicep", "AVM_Bicep"):
        run(cli, variant)
