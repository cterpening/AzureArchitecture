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
        if not args.avm:
            finance = folder.parent / "finance-baseline"
            finance.mkdir()
            for name in ("factory.json", "config.example.json"):
                shutil.copyfile(BICEP.parent / "finance-baseline" / name, finance / name)
        subprocess.run([args.bicep, "build", str(template), "--outfile", str(folder / "main.json")], check=True)
        cases = ["default", "warehouse"] if args.avm else ["default", "warehouse", "finance"]
        for case in cases:
            params = folder / "warehouse.bicepparam"
            source = "using 'main.bicep'\nparam sqlAdministratorLoginPassword = 'Temporary-fixture-123'\n"
            if case == "warehouse":
                source += "param salesWarehouse = {server: 'sample.database.windows.net', database: 'sales', integrationRuntime: 'PrivateSqlRuntime'}\n"
            if case == "finance":
                source += "param financeBaseline = loadJsonContent('../finance-baseline/config.example.json')\n"
            params.write_text(source, encoding="utf-8")
            subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                            "--resource-group", "rg-warehouse", "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = {r["type"].lower(): r for r in snapshot["predictedResources"]}
            pipeline = resources.get("microsoft.datafactory/factories/pipelines")
            service = resources.get("microsoft.datafactory/factories/linkedservices")
            if case == "finance":
                factory = {r["name"].split("/")[-1]: r["properties"] for r in snapshot["predictedResources"]
                           if r["type"].lower().startswith("microsoft.datafactory/factories/")}
                assert factory["FinanceSourceRuntime"]["type"] == "SelfHosted"
                assert factory["FinanceSourceSql"]["connectVia"]["referenceName"] == "FinanceSourceRuntime"
                assert factory["FinanceSourceSql"]["typeProperties"]["password"]["store"]["referenceName"] == "FinanceKeyVault"
                assert factory["FinanceDatabricks"]["typeProperties"]["authentication"] == "MSI"
                assert factory["FinanceServingSql"]["typeProperties"]["authenticationType"] == "SystemAssignedManagedIdentity"
                for name in ("FinanceKeyVault", "FinanceLake", "FinanceDatabricks", "FinanceServingSql"):
                    assert factory[name]["connectVia"]["referenceName"] == "FinanceManagedIR"
                activities = factory["FinanceLandingZoneBaseline"]["activities"]
                assert [a["name"] for a in activities] == [
                    "ExtractClosedBatch", "BuildDeltaLayers", "StageGold", "PublishValidatedSnapshot"]
                for preceding, following in zip(activities, activities[1:]):
                    assert following["dependsOn"] == [{"activity": preceding["name"], "dependencyConditions": ["Succeeded"]}]
                assert activities[0]["typeProperties"]["source"]["sqlReaderStoredProcedureName"] == "dbo.ReadFinanceBatch"
                assert activities[1]["typeProperties"]["notebookPath"] == "/Shared/finance/finance"
                assert activities[2]["typeProperties"]["sink"]["upsertSettings"]["keys"] == ["RunId", "AccountId"]
                assert set(activities[3]["typeProperties"]["storedProcedureParameters"]) == {
                    "RunId", "BatchDate", "RawCount", "SilverCount", "GoldCount", "TotalCents"}
                grants = [r for r in snapshot["predictedResources"] if r["type"].lower() == "microsoft.authorization/roleassignments"]
                assert len(grants) == 2
            elif case == "warehouse":
                assert pipeline["properties"]["activities"] == ACTIVITIES
                assert pipeline["properties"]["concurrency"] == 1
                assert pipeline["properties"]["parameters"]["batchId"]["type"] == "String"
                assert service["properties"]["connectVia"]["referenceName"] == "PrivateSqlRuntime"
                assert service["properties"]["typeProperties"] == {
                    "server": "sample.database.windows.net", "database": "sales", "encrypt": "mandatory",
                    "trustServerCertificate": False, "authenticationType": "SystemAssignedManagedIdentity"}
            else:
                assert pipeline is None and service is None
    print(f"Passed {len(cases)} Data Factory deployment snapshots.")


if __name__ == "__main__":
    main()
