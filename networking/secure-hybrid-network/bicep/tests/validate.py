"""Test the secure hybrid network's optional Bastion deployment without Azure access."""
import argparse
import ipaddress
import json
from pathlib import Path
import subprocess


def verify(template, sample):
    params = template["parameters"]
    resources = template["resources"]
    subnet_parameter = "bastionSubnetPrefix"
    if params["enableBastion"]["defaultValue"] is not True:
        raise AssertionError("Bastion must be enabled by default")
    if not sample["parameters"].keys() <= params.keys():
        raise AssertionError("The parameter example must use only supported inputs")
    for prefix in (params[subnet_parameter]["defaultValue"], sample["parameters"][subnet_parameter]["value"]):
        if ipaddress.ip_network(prefix).prefixlen > 26:
            raise AssertionError("New Azure Bastion deployments require a subnet of /26 or larger")
    network = next(r for r in resources if r["type"] == "Microsoft.Network/virtualNetworks")
    subnet = next(s for s in network["properties"]["subnets"] if s["name"] == "AzureBastionSubnet")
    assert subnet["properties"]["addressPrefix"] == "[parameters('bastionSubnetPrefix')]"
    host = next(r for r in resources if r["type"] == "Microsoft.Network/bastionHosts")
    conditional_ips = [r for r in resources if r["type"] == "Microsoft.Network/publicIPAddresses"
                       and r.get("condition") == "[parameters('enableBastion')]"]
    assert len(conditional_ips) == 1 and host["condition"] == conditional_ips[0]["condition"]
    ip_id = f"[resourceId('Microsoft.Network/publicIPAddresses', {conditional_ips[0]['name'][1:-1]})]"
    config = host["properties"]["ipConfigurations"][0]["properties"]
    assert config["publicIPAddress"]["id"] == ip_id and ip_id in host["dependsOn"]
    assert "/subnets/AzureBastionSubnet" in config["subnet"]["id"]
    vpn = next(r for r in resources if r["type"] == "Microsoft.Network/connections")
    assert "condition" not in vpn and params["vpnSharedKey"]["type"].lower() == "securestring"
    assert vpn["properties"]["sharedKey"] == "[parameters('vpnSharedKey')]"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    template = subprocess.check_output([args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--stdout"])
    sample = json.loads((root / "parameters.example.json").read_text(encoding="utf-8-sig"))
    verify(json.loads(template), sample)
    print("Bastion subnet, opt-out, public IP dependency, and VPN shared key checks passed.")


if __name__ == "__main__":
    main()
