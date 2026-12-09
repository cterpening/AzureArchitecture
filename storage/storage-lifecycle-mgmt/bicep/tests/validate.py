"""Confirm the default retention policy cannot delete archived mainframe files."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for source in root.glob("*.bicep"):
            shutil.copy(source, work)
        for name in ("", "archiveonlysample", "ststlifecycledev"):
            params = work / "case.bicepparam"
            inputs = "using './main.bicep'\n"
            if name:
                option = {"accountName": name, "principalId": "00000000-0000-4000-8000-000000000001"}
                (work / "option.json").write_text(json.dumps(option), encoding="utf-8")
                inputs += "param mainframeArchive = loadJsonContent('option.json')\n"
            params.write_text(inputs, encoding="utf-8")
            result = work / "case.snapshot.json"
            result.unlink(missing_ok=True)
            proc = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-audit",
                                   "--location", "eastus2", "--subscription-id", "00000000-0000-4000-8000-000000000001"],
                                  capture_output=True, text=True)
            document = json.loads(result.read_text(encoding="utf-8-sig")) if result.exists() else {}
            if name == "ststlifecycledev":
                assert "separate mainframe archive" in (str(document.get("diagnostics")) + proc.stderr)
                continue
            assert proc.returncode == 0 and not document["diagnostics"], (proc.stderr, document.get("diagnostics"))
            items = document["predictedResources"]
            policies = [r for r in items if r["type"].endswith("/managementPolicies")]
            assert len(policies) == 1 and "/ststlifecycledev/" in policies[0]["id"]
            grants = [r for r in items if r["type"].endswith("/roleAssignments")]
            stores = [r for r in items if r["type"].endswith("/storageAccounts")]
            if not name:
                assert len(stores) == 1 and not grants
                continue
            archive, = [r for r in stores if r["name"] == name]
            assert archive["properties"]["allowSharedKeyAccess"] is False and archive["properties"]["allowBlobPublicAccess"] is False
            containers = [r for r in items if r["type"].endswith("/containers")]
            assert {r["name"].split("/")[-1] for r in containers} == {"mainframe-raw", "mainframe-records"}
            assert all(r["properties"]["publicAccess"] == "None" for r in containers)
            assert {g["id"].split("/providers/Microsoft.Authorization/")[0] for g in grants} == {r["id"] for r in containers}
            assert all(g["properties"]["principalId"] == option["principalId"] for g in grants)
        print("Default, isolated archive and conflicting-account scenarios passed.")


if __name__ == "__main__":
    main()
