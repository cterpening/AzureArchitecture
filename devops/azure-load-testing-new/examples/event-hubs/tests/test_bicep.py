"""Verify the optional sender grant in the starter's full Bicep deployment."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3] / "bicep"


def main(binary):
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        for src in ROOT.glob("*.bicep"):
            shutil.copy(src, directory)
        for enabled in (False, True):
            config = """
param eventHubTarget = {
  subscriptionId: '00000000-0000-4000-8000-000000000001'
  resourceGroup: 'rg-events'
  namespace: 'qa-events'
  name: 'telemetry'
}
""" if enabled else ""
            param = directory / "case.bicepparam"
            param.write_text("using './main.bicep'\n" + config)
            subprocess.run([binary, "snapshot", str(param), "--mode", "overwrite", "--resource-group",
                            "rg-load", "--subscription-id", "00000000-0000-4000-8000-000000000002"], check=True)
            snapshot = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = snapshot["predictedResources"]
            load, = [r for r in resources if r["type"] == "Microsoft.LoadTestService/loadTests"]
            assert load["identity"]["type"] == "SystemAssigned"
            assert len(resources) == (2 if enabled else 1)
            if enabled:
                sender, = [r for r in resources if r["type"].endswith("/roleAssignments")]
                scope = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-events/providers/Microsoft.EventHub/namespaces/qa-events/eventhubs/telemetry"
                assert scope in sender["id"]
                assert sender["properties"]["roleDefinitionId"].endswith("2b629674-e913-4c01-ae53-ef4638d8f975")
                assert load["id"] in sender["properties"]["principalId"]
    print("Default and Event Hub scoped sender snapshots passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
