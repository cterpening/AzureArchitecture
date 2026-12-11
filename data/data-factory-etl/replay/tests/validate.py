"""Verify the primary and recovery Azure Data Factory deployments in both Bicep variants."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    config = json.loads((ROOT / "replay/config.example.json").read_text())
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for variant in ("bicep", "AVM_Bicep"):
            arm = folder / "main.json"
            subprocess.run([args.bicep, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(arm)], check=True)
            (folder / "config.json").write_text(json.dumps(config))
            params = folder / "replay.bicepparam"
            params.write_text("using './main.json'\nparam projectName = 'finance'\nparam location = 'eastus2'\n"
                              "param resourceSuffix = 'local'\nparam sqlAdminPassword = 'Local-Test-Only123!'\n"
                              "param regionalReplay = loadJsonContent('./config.json')\n")
            cmd = [args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                   "--resource-group", "rg-primary", "--subscription-id", "00000000-0000-0000-0000-000000000001"]
            subprocess.run(cmd, check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            resources = snapshot["predictedResources"]
            factories = [r for r in resources if r["type"].lower() == "microsoft.datafactory/factories"]
            assert {f["location"] for f in factories} == {"eastus2", "westus2"} and len(factories) == 2
            pipelines = [r for r in resources if r["type"].lower().endswith("/pipelines") and r["name"].endswith("/ReplayFinanceAudit")]
            assert len(pipelines) == 2 and pipelines[0]["properties"] == pipelines[1]["properties"]
            [activity] = pipelines[0]["properties"]["activities"]
            [script] = activity["typeProperties"]["scripts"]
            assert script["text"] == "EXEC dbo.ReplayFinanceRange @RunId, @BatchSize"
            assert {p["name"]: p["value"]["value"] for p in script["parameters"]} == {
                "RunId": "@pipeline().RunId", "BatchSize": "@pipeline().parameters.batchSize"}
            for factory in factories:
                primary = factory["location"] == "eastus2"
                assert factory["identity"]["type"] == "SystemAssigned"
                assert "/resourceGroups/" + ("rg-primary" if primary else config["recoveryResourceGroup"]) + "/" in factory["id"]
                [service] = [r["properties"] for r in resources if r["id"] == factory["id"] + "/linkedservices/FinanceReplaySql"]
                assert any(p["id"].startswith(factory["id"] + "/") for p in pipelines)
                assert service["typeProperties"]["authenticationType"] == "SystemAssignedManagedIdentity"
                assert service["typeProperties"]["server"] == config["sqlListener"]
                assert service["connectVia"]["referenceName"] == config["primaryRuntime" if primary else "recoveryRuntime"]
            for invalid in (dict(config, recoveryLocation="eastus2"), dict(config, recoveryFactoryName="adf-finance-dev-local")):
                (folder / "config.json").write_text(json.dumps(invalid))
                failed = subprocess.run(cmd, capture_output=True, text=True)
                result = (failed.stdout + failed.stderr) if failed.returncode else params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
                assert "Regional replay requires distinct factory names and Azure regions." in result, result[:1000]
            print(variant, "passed the two-region pipeline and invalid configuration checks.")


if __name__ == "__main__":
    main()
