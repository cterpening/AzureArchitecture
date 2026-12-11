"""Check both deployment stages, the chosen gateway and redundant IPv4 BGP links."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SUBSCRIPTION = "00000000-0000-0000-0000-000000000001"
WORKSPACE = f"/subscriptions/{SUBSCRIPTION}/resourceGroups/logs/providers/Microsoft.OperationalInsights/workspaces/er-logs"
ORDER = f"""using './template.json'
param circuitName = 'ckt-test'
param serviceProviderName = 'Test Provider'
param peeringLocation = 'Test Carrier Site'
param bandwidthMbps = 200
param logAnalyticsWorkspaceId = '{WORKSPACE}'
"""
ACTIVATE = """param privatePeering = {
  gatewayResourceGroup: 'network'
  gatewayName: 'er-test'
  gatewayLocation: 'westus2'
  interfaceCidr: '172.20.10.8/29'
  customerAsn: 65012
  vlanId: 211
}
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        template = directory / "template.json"
        subprocess.run([cli, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(template)], check=True)
        params = directory / "stage.bicepparam"
        command = [cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                   "--resource-group", "circuits", "--subscription-id", SUBSCRIPTION]
        for activated in (False, True):
            params.write_text(ORDER + (ACTIVATE if activated else ""), encoding="utf-8")
            subprocess.run(command, check=True)
            result = json.loads((directory / "stage.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
            resources = {r["type"].split("/")[-1]: r for r in result}
            types = {"expressRouteCircuits", "diagnosticSettings"}
            assert set(resources) == (types | {"peerings", "connections"} if activated else types)
            circuit = resources["expressRouteCircuits"]
            assert circuit["location"] == "eastus2" and circuit["sku"]["name"] == "Standard_MeteredData"
            assert circuit["properties"]["serviceProviderProperties"] == {
                "serviceProviderName": "Test Provider", "peeringLocation": "Test Carrier Site", "bandwidthInMbps": 200,
            }
            diag = resources["diagnosticSettings"]
            assert diag["id"].startswith(circuit["id"] + "/providers/Microsoft.Insights/")
            assert diag["properties"]["workspaceId"] == WORKSPACE
            assert diag["properties"]["logs"] == [{"category": "PeeringRouteLog", "enabled": True}]
            assert diag["properties"]["metrics"] == [{"category": "AllMetrics", "enabled": True}]
            if activated:
                peering = resources["peerings"]
                assert peering["id"] == circuit["id"] + "/peerings/AzurePrivatePeering"
                assert peering["properties"] == {
                    "peeringType": "AzurePrivatePeering", "peerASN": 65012, "vlanId": 211,
                    "primaryPeerAddressPrefix": "172.20.10.8/30", "secondaryPeerAddressPrefix": "172.20.10.12/30",
                }
                connection = resources["connections"]
                assert connection["location"] == "westus2" and connection["properties"]["connectionType"] == "ExpressRoute"
                assert connection["properties"]["peer"]["id"] == circuit["id"]
                assert connection["properties"]["virtualNetworkGateway1"]["id"] == (
                    f"/subscriptions/{SUBSCRIPTION}/resourceGroups/network/providers/Microsoft.Network/virtualNetworkGateways/er-test")
            print("Verified activated private peering" if activated else "Verified circuit ordering")
        for value, replacement, diagnostic in [
            ("172.20.10.8/29", "172.20.10.10/29", "Supply a canonical IPv4 /29"),
            ("65012", "12076", "Supply a customer ASN"),
        ]:
            params.write_text(ORDER + ACTIVATE.replace(value, replacement), encoding="utf-8")
            result = subprocess.run(command, capture_output=True, text=True)
            assert result.returncode and diagnostic in result.stdout + result.stderr, value


if __name__ == "__main__":
    main()
