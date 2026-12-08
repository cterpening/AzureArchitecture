"""Compile the SQL security module and verify the private network, backup and audit contracts."""
import argparse
import json
from pathlib import Path
import subprocess


def verify(template, sample):
    params = template["parameters"]
    resources = {r["type"].lower(): r for r in template["resources"]}
    server = resources["microsoft.sql/servers"]
    db = resources["microsoft.sql/servers/databases"]
    encryption = resources["microsoft.sql/servers/databases/transparentdataencryption"]
    assert params["sqlAdminPassword"]["type"].lower() == "securestring"
    assert server["properties"]["administratorLoginPassword"] == "[parameters('sqlAdminPassword')]"
    assert params["enablePrivateEndpoint"]["defaultValue"] is True
    assert server["properties"]["publicNetworkAccess"] == "[if(parameters('enablePrivateEndpoint'), 'Disabled', 'Enabled')]"
    assert resources["microsoft.sql/servers/firewallrules"]["condition"] == "[not(parameters('enablePrivateEndpoint'))]"
    assert encryption["properties"]["state"] == "Enabled"
    assert any("Microsoft.Sql/servers/databases" in item for item in encryption["dependsOn"])
    assert db["sku"]["name"] == "[parameters('databaseSku')]"
    dns_group = resources["microsoft.network/privateendpoints/privatednszonegroups"]
    for key in ("enablePrivateEndpoint", "privateEndpointSubnetId", "vnetId"):
        assert f"parameters('{key}')" in dns_group["condition"], f"DNS group is missing {key} guard"
    assert any("Microsoft.Network/privateEndpoints" in item for item in dns_group["dependsOn"])
    assert any("Microsoft.Network/privateDnsZones" in item for item in dns_group["dependsOn"])
    ltr = resources["microsoft.sql/servers/databases/backuplongtermretentionpolicies"]
    assert ltr["condition"] == "[and(parameters('enableLongTermRetention'), equals(parameters('environment'), 'prod'))]"
    assert [ltr["properties"][k] for k in ("weeklyRetention", "monthlyRetention", "yearlyRetention")] == ["P4W", "P12M", "P7Y"]
    audit = resources["microsoft.sql/servers/auditingsettings"]
    assert audit["condition"] == "[or(variables('auditToStorage'), variables('auditToMonitor'))]"
    assert audit["properties"]["isAzureMonitorTargetEnabled"] == "[variables('auditToMonitor')]"
    assert "listKeys(parameters('auditStorageAccountId')" in audit["properties"]["storageAccountAccessKey"]
    supplied = sample["parameters"]
    assert supplied["sqlAdminPassword"]["reference"]["secretName"] and "value" not in supplied["sqlAdminPassword"]
    assert supplied["privateEndpointSubnetId"]["value"].startswith(supplied["vnetId"]["value"] + "/subnets/")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    compiled = subprocess.check_output([args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--stdout"])
    sample = json.loads((root / "parameters.example.json").read_text(encoding="utf-8-sig"))
    verify(json.loads(compiled), sample)
    print("SQL private endpoint, public-mode firewall, TDE, retention, auditing and parameter checks passed.")


if __name__ == "__main__":
    main()
