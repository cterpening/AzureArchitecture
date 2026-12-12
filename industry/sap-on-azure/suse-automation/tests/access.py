import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parents[2]/"scripts/avm-bicep-batches"))
from check import snapshot

cli = os.getenv("BICEP_CLI","bicep")
with TemporaryDirectory() as temp:
    arm = Path(temp)/"share.json"
    subprocess.run([cli,"build",str(ROOT/"bicep/media.bicep"),"--outfile",str(arm)],check=True)
    params = {"storageAccountName":"stpilot","shareName":"install","readerGroupId":"11111111-1111-1111-1111-111111111111"}
    planned = snapshot(cli,arm,params,"pilot")
    grant, = planned["predictedResources"]
    props = grant["properties"]
    assert grant["type"].endswith("/roleAssignments") and "/fileServices/default/shares/install/" in grant["id"]
    assert props["principalId"] == params["readerGroupId"] and props["principalType"] == "Group"
    assert props["roleDefinitionId"].endswith("aba4ae5f-2193-4029-9191-0cb91df5e314")
print("Bicep grants one SMB data reader role on the existing media share.")
