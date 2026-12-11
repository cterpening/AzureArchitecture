"""Evaluate the native and AVM Bicep evidence container, retention, RBAC and access logs."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
WRITER, READER = "11111111-1111-1111-1111-111111111111", "22222222-2222-2222-2222-222222222222"


def check(binary, variant):
    with tempfile.TemporaryDirectory() as temporary:
        directory = Path(temporary)
        subprocess.run([binary, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(directory / "main.json")], check=True)
        for enabled in (False, True):
            params = directory / "verify.bicepparam"
            values = dict(retentionDays=90, writerPrincipalId=WRITER, readerPrincipalId=READER)
            params.write_text("using './main.json'\n" + (f"param custody = json('{json.dumps(values)}')\n" if enabled else ""),encoding="utf-8")
            subprocess.run([binary, "snapshot", str(params), "--mode", "overwrite", "--subscription-id",
                            "00000000-0000-0000-0000-000000000001", "--resource-group", "rg-proof", "--location","eastus2"],check=True)
            result = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not result["diagnostics"], result["diagnostics"]
            graph = result["predictedResources"]
            containers = [r for r in graph if r["type"].lower().endswith("/containers") and r["name"].endswith("evidence-custody")]
            assert len(containers) == int(enabled), containers
            if enabled:
                container, = containers
                assert container["properties"]["publicAccess"] == "None"
                policy, = [r for r in graph if r["type"].lower().endswith("/immutabilitypolicies")]
                assert policy["id"].lower().startswith(container["id"].lower()+"/")
                assert policy["properties"] == dict(immutabilityPeriodSinceCreationInDays=90,allowProtectedAppendWrites=False,allowProtectedAppendWritesAll=False)
                roles = {r["properties"]["principalId"]: r for r in graph if r["type"].lower().endswith("roleassignments")}
                for principal, role in [(WRITER,"ba92f5b4-2d11-453d-a403-e96b0029c9fe"),(READER,"2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")]:
                    assert roles[principal]["id"].lower().startswith(container["id"].lower()+"/providers/microsoft.authorization/")
                    assert roles[principal]["properties"]["roleDefinitionId"].endswith(role)
                diagnostic, = [r for r in graph if r["type"].lower().endswith("diagnosticsettings") and r["name"].endswith("evidence-blob-access")]
                assert {log["category"] for log in diagnostic["properties"]["logs"] if log["enabled"]} == {"StorageRead","StorageWrite","StorageDelete"}
        print(f"{variant} default and configured custody resources passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep",default="bicep")
    for variant in ("bicep","AVM_Bicep"):
        check(parser.parse_args().bicep,variant)
