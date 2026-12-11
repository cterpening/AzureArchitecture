"""Check native and AVM Bicep resources/grants for default and enabled catalog publication."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / "scripts" / "avm-bicep-batches"))
from check import build, snapshot


def check(cli):
    ws = "00000000-0000-0000-0000-000000000011"
    reader = ws[:-2] + "22"
    params = dict(workspaceId=ws, storageReaderObjectId=reader, databricksWorkspaceConnectionId=ws[:-2]+"33",
                  storageConnectionId=ws[:-2]+"44", catalogName="smb_retail")
    with TemporaryDirectory() as tmp:
        for variant in ("bicep","AVM_Bicep"):
            arm = Path(tmp) / (variant + ".json")
            build(cli, ROOT / variant / "main.bicep", arm)
            for enabled in (False,True):
                plan = snapshot(cli, arm, {"fabricCatalog":params} if enabled else {}, variant + str(enabled))
                resources = plan["predictedResources"]
                in_container = [r for r in resources if "/containers/smb-reporting" in r["id"]]
                connectors = [r for r in resources if r["type"].lower() == "microsoft.databricks/accessconnectors"]
                output = plan["outputs"]["fabricCatalogContract"]
                if not enabled:
                    assert not in_container and not connectors and not output
                    continue
                connector, = connectors
                assert connector["identity"]["type"] == "SystemAssigned" and connector["tags"]["DataClassification"] == "Confidential"
                container, = [r for r in in_container if r["type"].endswith("/containers")]
                assert container["properties"]["publicAccess"] == "None"
                grants = {r["properties"]["roleDefinitionId"].split("/")[-1]:r for r in resources
                          if r["type"].lower().endswith("roleassignments")}
                reader_grant = grants["2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"]
                assert reader_grant in in_container and reader_grant["properties"]["principalId"] == reader
                assert grants["ba92f5b4-2d11-453d-a403-e96b0029c9fe"] in in_container
                assert "/blobServices/" not in grants["db58b8e5-c6ad-4a2a-8342-4190687cbf4a"]["id"]
                assert ws in str(output) and "smb-reporting" in str(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep",default="bicep")
    check(parser.parse_args().bicep)
    print("Four Bicep publication snapshots passed.")
