"""Verify the configured edge publisher and cloud archive contracts in both Bicep variants."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)
        for variant in ("bicep", "AVM_Bicep"):
            subprocess.run([cli, "build", str(ROOT / variant / "main.bicep"), "--outfile", str(path / "main.json")], check=True)
            params = path / "edge.bicepparam"
            sample = json.loads((ROOT / "edge/cloud.example.json").read_text())
            (path / "roles.json").write_text(json.dumps(sample))
            params.write_text("using './main.json'\nparam projectName = 'press'\nparam owner = 'ops'\nparam costCenter = 'factory'\n"
                              "param edgeTelemetry = loadJsonContent('./roles.json')\n")
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2", "--resource-group", "rg-edge",
                            "--subscription-id", "00000000-0000-0000-0000-000000000003"], check=True)
            snap = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snap["diagnostics"], snap["diagnostics"]
            grants = [r for r in snap["predictedResources"] if r["type"].lower().endswith("/roleassignments")]
            expected = {"2b629674-e913-4c01-ae53-ef4638d8f975": ("/eventhubs/iot-events/", "1"),
                        "a638d3c7-ab3a-418d-83e6-5f17a39d4fde": ("/eventhubs/iot-events/", "2"),
                        "ba92f5b4-2d11-453d-a403-e96b0029c9fe": ("/containers/edge-measurements/", "2")}
            for role, (scope, identity) in expected.items():
                grant = next(r for r in grants if r["properties"]["roleDefinitionId"].endswith(role))
                assert scope in grant["id"].lower() and grant["properties"]["principalId"].endswith(identity)
            worker = next(r for r in snap["predictedResources"] if r["type"].lower() == "microsoft.app/containerapps")
            assert worker["properties"]["template"]["scale"] == {"minReplicas": 1, "maxReplicas": 1}
            assert worker["properties"]["template"]["containers"][0]["image"] == sample["cloudArchiver"]["image"]
            assert "ingress" not in worker["properties"]["configuration"]
            print(variant, "measurement storage, scoped roles and background archive worker passed")


if __name__ == "__main__":
    main()
