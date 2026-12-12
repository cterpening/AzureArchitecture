import os
from pathlib import Path
import sys
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import snapshot

cli = os.getenv("BICEP_CLI", "bicep")
with TemporaryDirectory() as folder:
    out = Path(folder)/"job.json"
    subprocess.run([cli,"build",str(ROOT/"bicep/job.bicep"),"--outfile",str(out)],check=True)
    prefix = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/"
    iam = prefix + "Microsoft.ManagedIdentity/userAssignedIdentities/pull"
    image = "pilot.azurecr.io/rc@sha256:" + "a"*64
    params = dict(name="raincode", location="eastus", environmentId=prefix+"Microsoft.App/managedEnvironments/private",
                  registryHost="pilot.azurecr.io", registryIdentityId=iam, licensedImage=image)
    job, = snapshot(cli,out,params,"compiler")["predictedResources"]
    config = job["properties"]["configuration"]
    assert config["triggerType"] == "Manual" and config["replicaRetryLimit"] == 0
    assert config["registries"] == [{"server":"pilot.azurecr.io","identity":iam}]
    assert job["properties"]["template"]["containers"][0]["image"] == image
    print("Manual container job, registry identity and approved image verified.")
