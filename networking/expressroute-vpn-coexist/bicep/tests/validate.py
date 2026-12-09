"""Check the compiled network topology and its optional resources."""
import argparse
import json
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("--bicep", default="bicep")
cli = parser.parse_args().bicep
source = Path(__file__).resolve().parents[1] / "main.bicep"
result = subprocess.run([cli, "build", str(source), "--no-restore", "--stdout"],
                        capture_output=True, text=True, encoding="utf-8", check=True)
arm = json.loads(result.stdout)
resources = arm["resources"]
def of_type(name):
    return [r for r in resources if r["type"].lower() == name.lower()]

monitoring = [of_type(name)[0] for name in ("Microsoft.Insights/diagnosticSettings",
              "Microsoft.OperationalInsights/workspaces", "Microsoft.ManagedIdentity/userAssignedIdentities")]
assert arm["parameters"]["enableMonitoring"]["defaultValue"] is True
assert all(r["condition"] == "[parameters('enableMonitoring')]" for r in monitoring)
assert "vpngw-" in monitoring[0]["scope"]
gateways = {g["properties"]["gatewayType"]: g for g in of_type("Microsoft.Network/virtualNetworkGateways")}
assert gateways["Vpn"]["properties"]["sku"]["name"] == "VpnGw2AZ"
assert "condition" not in gateways["Vpn"]
assert arm["parameters"]["enableExpressRoute"]["defaultValue"] is False
assert gateways["ExpressRoute"]["condition"] == "[parameters('enableExpressRoute')]"
assert gateways["ExpressRoute"]["properties"]["sku"]["name"] == "ErGw1AZ"
ips = of_type("Microsoft.Network/publicIPAddresses")
assert len(ips) == 2 and sum("condition" in ip for ip in ips) == 1
assert all(ip["zones"] == ["1", "2", "3"] for ip in ips)
assert all("GatewaySubnet" in g["properties"]["ipConfigurations"][0]["properties"]["subnet"]["id"] for g in gateways.values())
tunnel = of_type("Microsoft.Network/connections")[0]["properties"]
assert tunnel["connectionType"] == "IPsec" and tunnel["sharedKey"] == "[parameters('sharedKey')]"
assert arm["parameters"]["sharedKey"]["type"].lower() == "securestring"
assert "defaultValue" not in arm["parameters"]["sharedKey"]
assert "vpn" in tunnel["virtualNetworkGateway1"]["id"] and "localNetworkGateways" in tunnel["localNetworkGateway2"]["id"]
