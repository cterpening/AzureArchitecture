"""Compile and evaluate the base and opt-in media deployments."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
RECEIVER = "00000000-0000-0000-0000-000000000001"
SENDER = "00000000-0000-0000-0000-000000000002"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        shutil.copyfile(ROOT / "main.bicep", root / "main.bicep")
        for enabled in (False, True):
            params = root / "case.bicepparam"
            config = "using 'main.bicep'\n"
            if enabled:
                config += ("param capacityAdministrators = ['admin@example.org']\nparam mediaQoE = {\n"
                           f" workspaceIdentityId: '{RECEIVER}'\n producerIdentityId: '{SENDER}'\n}}\n")
            params.write_text(config)
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                "--resource-group", "rg-qoe", "--subscription-id", "00000000-0000-0000-0000-000000000066"], check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = snapshot["predictedResources"]
            capacity, = [r for r in resources if r["type"] == "Microsoft.Fabric/capacities"]
            assert capacity["name"] == "fabricfabricrtadev"
            assert capacity["properties"]["administration"]["members"] == (["admin@example.org"] if enabled else [])
            groups = [r for r in resources if r["type"].endswith("/consumergroups")]
            roles = [r for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"]
            assert len(groups) == int(enabled) and len(roles) == 2*int(enabled)
            if enabled:
                hub, = [r for r in resources if r["type"].endswith("/eventhubs")]
                assert groups[0]["id"] == hub["id"] + "/consumergroups/media-qoe"
                assert all(r["id"].startswith(hub["id"] + "/providers/") for r in roles)
                assert {(r["properties"]["principalId"], r["properties"]["roleDefinitionId"].split("/")[-1])
                        for r in roles} == {(SENDER, "2b629674-e913-4c01-ae53-ef4638d8f975"),
                                            (RECEIVER, "a638d3c7-ab3a-418d-83e6-5f17a39d4fde")}
    print("Two Fabric media Bicep snapshots passed.")


if __name__ == "__main__":
    main()
