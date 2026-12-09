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
assert of_type("Microsoft.Network/virtualWans")[0]["properties"]["type"] == "Standard"
hub = of_type("Microsoft.Network/virtualHubs")[0]
assert "virtualWans" in hub["properties"]["virtualWan"]["id"]
for name in ("vpnGateways", "expressRouteGateways"):
    gateway = of_type("Microsoft.Network/" + name)[0]
    assert "virtualHubs" in gateway["properties"]["virtualHub"]["id"]
assert "condition" not in of_type("Microsoft.Network/vpnGateways")[0]
assert arm["parameters"]["enableExpressRouteGateway"]["defaultValue"] is False
assert of_type("Microsoft.Network/expressRouteGateways")[0]["condition"] == "[parameters('enableExpressRouteGateway')]"
assert len(arm["variables"]["spokePrefixes"]) == 2
connections = of_type("Microsoft.Network/virtualHubs/hubVirtualNetworkConnections")[0]
assert "spokePrefixes" in connections["copy"]["count"]
assert "virtualNetworks" in connections["properties"]["remoteVirtualNetwork"]["id"]
