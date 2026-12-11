"""Check the pool identity and private container roles from the optional Bicep deployments."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def check(cli):
    with tempfile.TemporaryDirectory() as tmp:
        for variant in ("bicep", "AVM_Bicep"):
            folder = Path(tmp, variant)
            folder.mkdir()
            for file in (ROOT / variant).glob("*.bicep"):
                shutil.copy2(file, folder)
            for enabled in (False, True):
                path = folder / "case.bicepparam"
                path.write_text("using './main.bicep'\nparam environment = 'dev'\nparam projectName = 'mfbatch'\n"
                                f"param enableMainframeBatch = {str(enabled).lower()}\n")
                subprocess.run([cli, "snapshot", str(path), "--mode", "overwrite", "--subscription-id",
                                "00000000-0000-0000-0000-000000000001", "--resource-group", "rg-mf"], check=True)
                plan = json.loads(path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
                rows = plan["predictedResources"]
                identity = [r for r in rows if r["name"] == "id-ledger-mfbatch-dev"]
                blobs = [r for r in rows if r["type"].endswith("/containers") and
                         r["name"].split("/")[-1] in ("ledger-input", "ledger-control")]
                grants = [r for r in rows if r["type"].endswith("/roleAssignments") and "/containers/ledger-" in r["id"]]
                pool, = [r for r in rows if r["type"].lower() == "microsoft.batch/batchaccounts/pools"]
                if not enabled:
                    assert not identity and not blobs and not grants and not pool.get("identity")
                    continue
                assert len(identity) == 1 and len(blobs) == 2 and len(grants) == 2
                assert pool["identity"]["type"] == "UserAssigned" and set(pool["identity"]["userAssignedIdentities"]) == {identity[0]["id"]}
                expected = {"ledger-input": "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1", "ledger-control": "ba92f5b4-2d11-453d-a403-e96b0029c9fe"}
                assert all(r["properties"]["publicAccess"] == "None" for r in blobs)
                for grant in grants:
                    container = grant["id"].rsplit("/providers/", 1)[0].split("/")[-1]
                    assert grant["properties"]["roleDefinitionId"].endswith("/" + expected[container])
                    assert grant["properties"]["principalType"] == "ServicePrincipal"


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
    print("Default and ledger-enabled snapshots passed for native and AVM Bicep.")
