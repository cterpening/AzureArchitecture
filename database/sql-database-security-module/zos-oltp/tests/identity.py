from pathlib import Path
import os
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[2] / "scripts/avm-bicep-batches"))
from check import snapshot

cli = os.getenv("BICEP_CLI", "bicep")
with TemporaryDirectory() as directory:
    out = Path(directory) / "identity.json"
    subprocess.run([cli, "build", str(ROOT/"bicep/identity.bicep"), "--outfile", str(out)], check=True)
    issuer = "https://test.oic.prod-aks.azure.com/example/cluster/"
    resources = snapshot(cli, out, {"name": "pilot-terminal", "location": "eastus", "issuer": issuer}, "terminal")["predictedResources"]
    cred, = [r for r in resources if r["type"].endswith("federatedIdentityCredentials")]
    assert cred["properties"] == {"audiences": ["api://AzureADTokenExchange"], "issuer": issuer, "subject": "system:serviceaccount:zos-pilot:terminal"}
    print("Exact terminal issuer, audience and service account verified.")
