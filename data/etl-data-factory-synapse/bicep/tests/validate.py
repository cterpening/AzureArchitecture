"""Evaluate the default starter and its optional Data Factory reporting pipeline."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


BICEP = Path(__file__).resolve().parents[1]
ACTIVITIES = json.loads((BICEP.parent / "warehouse/activities.json").read_text(encoding="utf-8"))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--avm", action="store_true", help="Exercise the Bicep implementation with Azure Verified Modules.")
    args = parser.parse_args()
    template = (BICEP.parent / "AVM_Bicep" if args.avm else BICEP) / "main.bicep"
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp) / "bicep"
        folder.mkdir()
        (folder.parent / "warehouse").mkdir()
        shutil.copyfile(template, folder / "main.bicep")
        shutil.copyfile(BICEP.parent / "warehouse/activities.json", folder.parent / "warehouse/activities.json")
        subprocess.run([args.bicep, "build", str(template), "--outfile", str(folder / "main.json")], check=True)
        for configured in (False, True):
            params = folder / "warehouse.bicepparam"
            source = "using 'main.bicep'\nparam sqlAdministratorLoginPassword = 'Temporary-fixture-123'\n"
            if configured:
                source += "param salesWarehouse = {server: 'sample.database.windows.net', database: 'sales', integrationRuntime: 'PrivateSqlRuntime'}\n"
            params.write_text(source, encoding="utf-8")
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-warehouse", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = {r["type"].lower(): r for r in snapshot["predictedResources"]}
            pipeline = resources.get("microsoft.datafactory/factories/pipelines")
            service = resources.get("microsoft.datafactory/factories/linkedservices")
            if configured:
                assert pipeline["properties"]["activities"] == ACTIVITIES
                assert pipeline["properties"]["concurrency"] == 1
                assert pipeline["properties"]["parameters"]["batchId"]["type"] == "String"
                assert service["properties"]["connectVia"]["referenceName"] == "PrivateSqlRuntime"
                assert service["properties"]["typeProperties"] == {
                    "server": "sample.database.windows.net", "database": "sales", "encrypt": "mandatory",
                    "trustServerCertificate": False, "authenticationType": "SystemAssignedManagedIdentity"}
            else:
                assert pipeline is None and service is None
    print("Default and configured warehouse snapshots passed.")


if __name__ == "__main__":
    main()
