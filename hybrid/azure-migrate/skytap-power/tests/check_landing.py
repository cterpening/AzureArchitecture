import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import snapshot

cli = os.getenv("BICEP_CLI", "bicep")
with TemporaryDirectory() as directory:
    template = Path(directory, "landing.json")
    subprocess.run([cli, "build", ROOT / "bicep/landing.bicep", "--outfile", template], check=True)
    params = {"storageAccountName": "powerpilot", "backupWriterObjectId": "11111111-1111-1111-1111-111111111111",
              "restoreReaderObjectId": "22222222-2222-2222-2222-222222222222"}
    resources = snapshot(cli, template, params, "power")["predictedResources"]
    container, = [r for r in resources if r["type"].endswith("/containers")]
    assert container["properties"]["publicAccess"] == "None" and container["id"].endswith("/containers/skytap-power-pilot")
    grants = [r for r in resources if r["type"].endswith("/roleAssignments")]
    assert len(grants) == 2
    expected = {params["backupWriterObjectId"]: "ba92f5b4-2d11-453d-a403-e96b0029c9fe",
                params["restoreReaderObjectId"]: "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"}
    for grant in grants:
        assert container["id"] in grant["id"]
        assert grant["properties"]["roleDefinitionId"].endswith(expected[grant["properties"]["principalId"]])
    print("Private transfer container and both scoped roles verified.")
