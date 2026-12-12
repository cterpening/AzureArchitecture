"""Evaluate the Azure Local-only broker and RemoteApp setup without an Azure subscription."""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[2] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]


def main(cli):
    with tempfile.TemporaryDirectory() as folder:
        template = Path(folder) / "main.json"
        subprocess.run([cli, "build", str(ROOT / "main.bicep"), "--outfile", str(template)], check=True)
        values = {"pilotGroupId": "00000000-0000-0000-0000-000000000011",
                  "logAnalyticsWorkspaceId": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log"}
        state = snapshot(cli, template, values, "local")
        resources = {r["id"].lower(): r for r in state["predictedResources"]}
        config = state["outputs"]["enrollment"]
        pool = resources[config["poolId"].lower()]
        app = resources[config["appId"].lower()]
        workspace = resources[config["workspaceId"].lower()]
        group = resources[app["id"].lower().rsplit("/applications/",1)[0]]
        assert pool["properties"]["preferredAppGroupType"] == "RailApplications"
        assert group["properties"]["hostPoolArmPath"] == pool["id"] and group["properties"]["applicationGroupType"] == "RemoteApp"
        assert workspace["properties"]["applicationGroupReferences"] == [group["id"]]
        assert app["properties"]["filePath"] == r"C:\Program Files\AvdPilot\ProfilePad.exe"
        assert app["properties"]["commandLineSetting"] == "DoNotAllow" and app["properties"]["showInPortal"]
        assert any(r["id"].lower().startswith(group["id"].lower() + "/providers/microsoft.authorization/roleassignments/")
                   and r["properties"]["principalId"] == values["pilotGroupId"] for r in resources.values())
        assert resources[pool["id"].lower()+"/providers/microsoft.insights/diagnosticsettings/broker"]["properties"]["workspaceId"] == values["logAnalyticsWorkspaceId"]
        assert all(r["type"].lower() != "microsoft.compute/virtualmachines" for r in resources.values())
        print("The dedicated pool publishes the pilot executable, workspace and pilot assignment with broker diagnostics.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    main(parser.parse_args().bicep)
