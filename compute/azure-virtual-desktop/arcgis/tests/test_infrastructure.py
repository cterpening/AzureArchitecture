"""Evaluate ArcGIS Pro desktop properties in the native and AVM templates."""
import argparse
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT.parents[1] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
checks = runpy.run_path(str(TOOLS / "check.py"))
GROUP = "00000000-0000-0000-0000-000000000019"
IMAGE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/images/providers/Microsoft.Compute/galleries/desktop/images/arcgis/versions/4.2.1"
ROLE = "1d18fff3-a72a-46b5-b4a9-0b38a3cd7e63"


def run(cli):
    for root in ("bicep", "AVM_Bicep"):
        with tempfile.TemporaryDirectory() as folder:
            arm = Path(folder) / "main.json"
            subprocess.run([cli, "build", str(ROOT / root / "main.bicep"), "--outfile", str(arm)], check=True)
            base = {"projectName": "gistest", "resourceSuffix": "gis01", "adminPassword": "Local-Fixture-4!Only", "utcValue": "2026-01-01T00:00:00Z"}
            profile = {"gallery_image_version_id": IMAGE, "desktop_group_object_id": GROUP}
            for enabled in (False, True):
                params = {**base, "arcgisPro": profile} if enabled else base
                state = checks["snapshot"](cli, arm, params, "enabled" if enabled else "default")["predictedResources"]
                hosts = [r["properties"] for r in state if r["type"].lower() == "microsoft.compute/virtualmachines"]
                group, = [r["id"] for r in state if r["type"].lower() == "microsoft.desktopvirtualization/applicationgroups"]
                grants = [r for r in state if r["type"].lower() == "microsoft.authorization/roleassignments" and r["properties"]["principalId"] == GROUP]
                assert len(hosts) == 2
                if enabled:
                    assert all(h["storageProfile"]["imageReference"] == {"id": IMAGE} and h["licenseType"] == "Windows_Client" and
                               h["hardwareProfile"]["vmSize"] == "Standard_NV12ads_A10_v5" for h in hosts)
                    grant, = grants
                    assert grant["id"].lower().startswith(group.lower() + "/providers/microsoft.authorization/roleassignments/")
                    assert grant["properties"]["roleDefinitionId"].endswith(ROLE) and grant["properties"]["principalType"] == "Group"
                else:
                    assert not grants
                    assert all(h["storageProfile"]["imageReference"]["sku"] == "win11-25h2-avd" for h in hosts)
            try:
                checks["snapshot"](cli, arm, {**base, "arcgisPro": {**profile, "gallery_image_version_id": IMAGE.rsplit("/", 1)[0] + "/latest"}}, "mutable")
            except (ValueError, RuntimeError) as error:
                assert "Pin the Azure Compute Gallery" in str(error), error
            else:
                raise AssertionError("Mutable image alias accepted")
            print(root, "default, licensed desktop and mutable image checks passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    run(parser.parse_args().bicep)
