from pathlib import Path
import os
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import snapshot
sys.path.insert(0, str(ROOT))
from vendor import commands

cli = os.getenv("BICEP_CLI", "bicep")
with TemporaryDirectory() as directory:
    folder = Path(directory)
    out = folder / "managedDb.json"
    subprocess.run([cli, "build", str(ROOT/"bicep/database.bicep"), "--outfile", str(out)], check=True)
    resources = snapshot(cli, out, {"managedInstanceName":"private-mi", "databaseName":"IMSPilotTrial", "location":"eastus"}, "imsql")["predictedResources"]
    resource, = resources
    assert resource["id"].endswith("/Microsoft.Sql/managedInstances/private-mi/databases/IMSPilotTrial")
    dbd, psb = commands("IMSPilotTrial", folder)
    assert ":DbName=IMSPilotTrial" in dbd and ":CreateDatabase=False" in dbd
    assert Path(dbd[2][len(":Files="):]).is_file() and Path(psb[-1]).is_file()
    try:
        commands("master", folder)
    except ValueError:
        pass
    else:
        raise AssertionError("Shared database selected")
    print("Isolated MI database, vendor generation arguments and source paths verified.")
