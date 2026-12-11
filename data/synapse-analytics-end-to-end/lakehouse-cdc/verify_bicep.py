"""Evaluate and compare the opt-in capture resources at both published entry points."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
JOB = "00000000-0000-0000-0000-000000000001"
PRODUCER = "00000000-0000-0000-0000-000000000002"
CAPTURE = """
param cdcCapture = {
  namespace: 'inventory-cdc-sample'
  jobPrincipalId: 'JOB'
  producerPrincipalId: 'PRODUCER'
}
""".replace("JOB", JOB).replace("PRODUCER", PRODUCER)


def check(cli):
    with tempfile.TemporaryDirectory() as scratch:
        tmp = Path(scratch)
        before = None
        for variant in ("bicep", "AVM_Bicep"):
            work = tmp / variant
            work.mkdir()
            for src in (ROOT / variant).glob("*.bicep"):
                shutil.copy2(src, work)
            inputs = work / "capture.bicepparam"
            inputs.write_text("using './main.bicep'\nparam projectName = 'cdctest'\n"
                              "param location = 'eastus'\nparam resourceSuffix = 'sample'\n"
                              "param synapseAdminPassword = 'Local-fixture-42!'\n" + CAPTURE)
            subprocess.run([cli, "snapshot", str(inputs), "--mode", "overwrite", "--resource-group", "rg-test",
                            "--subscription-id", JOB], check=True)
            snapshot = json.loads(inputs.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            rows = [r for r in snapshot["predictedResources"] if "inventory-cdc-sample" in r["id"]
                    or "/containers/cdc-" in r["id"]]
            assert len(rows) == 8
            namespace, = [r for r in rows if r["type"].lower() == "microsoft.eventhub/namespaces"]
            hub, = [r for r in rows if r["type"].lower().endswith("/eventhubs")]
            assert namespace["properties"]["disableLocalAuth"] and namespace["properties"]["publicNetworkAccess"] == "Disabled"
            assert namespace["identity"]["type"] == "SystemAssigned"
            capture = hub["properties"]["captureDescription"]
            assert capture["encoding"] == "Avro" and capture["intervalInSeconds"] == 60 and capture["skipEmptyArchives"]
            dest = capture["destination"]
            assert dest["identity"]["type"] == "SystemAssigned" and dest["properties"]["blobContainer"] == "cdc-capture"
            assert dest["properties"]["storageAccountResourceId"].endswith("/storageAccounts/stcdctestsample")
            roles = [r for r in rows if r["type"].lower().endswith("/roleassignments")]
            expected = {(JOB, "cdc-capture", "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"),
                        (JOB, "cdc-validated", "ba92f5b4-2d11-453d-a403-e96b0029c9fe"),
                        (PRODUCER, "inventory", "2b629674-e913-4c01-ae53-ef4638d8f975")}
            assert len(roles) == 4
            actual = {(r["properties"].get("principalId"), r["id"].rsplit("/providers/", 1)[0].split("/")[-1],
                       r["properties"]["roleDefinitionId"].split("/")[-1]) for r in roles}
            assert expected <= actual
            assert any(scope == "cdc-capture" and role == "ba92f5b4-2d11-453d-a403-e96b0029c9fe" for _, scope, role in actual)
            resources = {r["id"]: r.get("properties", {}) for r in rows}
            assert before is None or resources == before
            before = resources


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
    print("Both entry points predicted the same eight capture, access and storage resources.")
