"""Verify the default VNet flow log and the explicitly selected historical NSG target."""
import argparse
import json
from pathlib import Path
import subprocess


def verify(template):
    params = template["parameters"]
    resources = {r["type"].lower(): r for r in template["resources"]}
    vnet = resources["microsoft.network/virtualnetworks"]
    flow = resources["microsoft.network/networkwatchers/flowlogs"]
    assert params["useLegacyNsgFlowLog"]["defaultValue"] is False
    assert vnet["condition"] == "[not(parameters('useLegacyNsgFlowLog'))]"
    target = flow["properties"]["targetResourceId"]
    assert target.startswith("[if(parameters('useLegacyNsgFlowLog'), resourceId('Microsoft.Network/networkSecurityGroups',")
    assert ", resourceId('Microsoft.Network/virtualNetworks'," in target
    assert "if(parameters('useLegacyNsgFlowLog'), format('fl-{0}-{1}'" in flow["name"]
    assert ", format('fl-vnet-{0}-{1}'" in flow["name"]
    assert "Microsoft.Network/networkSecurityGroups" in vnet["properties"]["subnets"][0]["properties"]["networkSecurityGroup"]["id"]
    assert flow["properties"]["enabled"] is True and flow["properties"]["retentionPolicy"]["days"] == 30
    settings = flow["properties"]["flowAnalyticsConfiguration"]["networkWatcherFlowAnalyticsConfiguration"]
    assert settings["enabled"] is True and "Microsoft.OperationalInsights/workspaces" in settings["workspaceResourceId"]
    assert "customerId" in settings["workspaceId"] and settings["workspaceRegion"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    source = Path(__file__).resolve().parents[1] / "main.bicep"
    result = subprocess.check_output([args.bicep, "build", str(source), "--no-restore", "--stdout"])
    verify(json.loads(result))
    print("Default VNet target, legacy NSG target and Traffic Analytics checks passed.")


if __name__ == "__main__":
    main()
