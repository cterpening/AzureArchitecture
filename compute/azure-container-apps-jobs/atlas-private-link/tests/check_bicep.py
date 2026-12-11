"""Check that the Bicep private endpoint requests the Atlas-owned service on the actual client subnet."""
import argparse
from pathlib import Path
from tempfile import TemporaryDirectory
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parents[2] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot

if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("--bicep",default="bicep")
    bicep = cli.parse_args().bicep
    sub = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/"
    service = sub + "atlas/providers/Microsoft.Network/privateLinkServices/pls_fixture"
    subnet = sub + "client/providers/Microsoft.Network/virtualNetworks/hub/subnets/pe"
    with TemporaryDirectory() as tmp:
        arm = Path(tmp)/"azure.json"
        build(bicep,ROOT/"bicep/main.bicep",arm)
        for region in ("eastus2","westeurope"):
            values = dict(region=region,clusterName="atlasretail",subnetId=subnet,atlasServiceResourceId=service,
                          atlasServiceName="pls_fixture",environment="test",owner="ops",costCenter="cc1")
            result = snapshot(bicep,arm,values,region)
            endpoint, = result["predictedResources"]
            assert endpoint["location"] == region and endpoint["properties"]["subnet"]["id"] == subnet
            requested, = endpoint["properties"]["manualPrivateLinkServiceConnections"]
            assert requested["properties"]["privateLinkServiceId"] == service and requested["name"] == "pls_fixture"
            assert endpoint["tags"]["DataClassification"] == "Confidential"
    print("Both Bicep regional endpoint requests passed.")
