"""Check evaluated Bicep storage controls and role scopes for the device model store."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    module = Path(__file__).resolve().parents[1] / "bicep" / "edge-models.bicep"
    reader = "00000000-0000-0000-0000-000000000011"
    publisher = "00000000-0000-0000-0000-000000000012"
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder)
        subprocess.run([cli, "build", str(module), "--outfile", str(path / "store.json")], check=True)
        params = path / "store.bicepparam"
        params.write_text("using './store.json'\nparam location = 'eastus2'\nparam tags = {}\n"
            f"param settings = {{ accountName: 'stmodels', readerId: '{reader}', publisherId: '{publisher}' }}\n")
        subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                        "--resource-group", "rg-edge", "--subscription-id", "00000000-0000-0000-0000-000000000003"], check=True)
        snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
        assert not snapshot["diagnostics"], snapshot["diagnostics"]
        resources = snapshot["predictedResources"]
        account = next(r for r in resources if r["type"].lower().endswith("/storageaccounts"))
        assert not account["properties"]["allowSharedKeyAccess"] and not account["properties"]["allowBlobPublicAccess"]
        container = next(r for r in resources if r["type"].lower().endswith("/containers"))
        assert container["properties"]["publicAccess"] == "None"
        roles = {r["properties"]["principalId"]: r for r in resources if r["type"].lower().endswith("/roleassignments")}
        assert roles[reader]["properties"]["roleDefinitionId"].endswith("2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")
        assert roles[publisher]["properties"]["roleDefinitionId"].endswith("ba92f5b4-2d11-453d-a403-e96b0029c9fe")
        assert all(r["id"].startswith(container["id"] + "/") for r in roles.values())
        print("Private model artifact storage and two container-scoped data roles passed")


if __name__ == "__main__":
    main()
