"""Compile the network security module and verify segmentation and the public-web opt-out."""
import argparse
import ipaddress
import json
from pathlib import Path
import subprocess


def verify(template, sample):
    params = template["parameters"]
    resources = template["resources"]
    network = next(r for r in resources if r["type"] == "Microsoft.Network/virtualNetworks")
    nsgs = {r["name"]: r for r in resources if r["type"] == "Microsoft.Network/networkSecurityGroups"}
    bound = set()
    supplied = sample["parameters"]
    vnet_range = ipaddress.ip_network(supplied["vnetAddressSpace"]["value"])
    ranges = []
    for subnet in network["properties"]["subnets"]:
        tier = subnet["name"].removesuffix("-subnet")
        props = subnet["properties"]
        cidr = ipaddress.ip_network(supplied[tier + "SubnetPrefix"]["value"])
        assert cidr.subnet_of(vnet_range) and not any(cidr.overlaps(other) for other in ranges)
        ranges.append(cidr)
        assert props["addressPrefix"] == f"[parameters('{tier}SubnetPrefix')]"
        nsg_symbol = "nsgMgmtName" if tier == "management" else "nsg" + tier.capitalize() + "Name"
        assert f"[variables('{nsg_symbol}')]" in nsgs
        nsg_id = props["networkSecurityGroup"]["id"]
        assert f"variables('{nsg_symbol}')" in nsg_id and nsg_id in network["dependsOn"]
        assert "parameters('enableServiceEndpoints')" in props["serviceEndpoints"]
        bound.add(tier)
    assert bound == {"web", "app", "data", "management"} and len(nsgs) == 4
    rules = nsgs["[variables('nsgWebName')]"]["properties"]["securityRules"]
    internet = {r["properties"]["destinationPortRange"]: r["properties"]["access"] for r in rules
                if r["name"] in {"AllowHTTPSInbound", "AllowHTTPInbound"}}
    assert set(internet) == {"443", "80"}
    assert all(value == "[if(parameters('allowInternetToWeb'), 'Allow', 'Deny')]" for value in internet.values())
    assert params["allowInternetToWeb"]["defaultValue"] is True
    assert params["enableFlowLogs"]["defaultValue"] is False and supplied["enableFlowLogs"]["value"] is False
    settings = [r for r in resources if r["type"] == "Microsoft.Insights/diagnosticSettings"]
    assert len(settings) == 4 and all(r["condition"] == "[not(empty(parameters('logAnalyticsWorkspaceId')))]" for r in settings)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    compiled = subprocess.check_output([args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--stdout"])
    sample = json.loads((root / "parameters.json").read_text(encoding="utf-8-sig"))
    verify(json.loads(compiled), sample)
    print("Network CIDRs, subnet-to-NSG dependencies, public web opt-out and diagnostic conditions passed.")


if __name__ == "__main__":
    main()
