import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parents[2]/"scripts/avm-bicep-batches"))
from check import snapshot
cli=os.getenv("BICEP_CLI","bicep")
with TemporaryDirectory() as directory:
    out=Path(directory)/"hub.json"
    subprocess.run([cli,"build",str(ROOT/"bicep/hub.bicep"),"--outfile",str(out)],check=True)
    for name in ("qlik-pilot","precisely-pilot"):
        params=dict(namespaceName="pilotns",hubName=name,senderObjectId="11111111-1111-1111-1111-111111111111",receiverObjectId="22222222-2222-2222-2222-222222222222")
        resources=snapshot(cli,out,params,name)["predictedResources"]
        hub,=[r for r in resources if r["type"].endswith("eventhubs")]
        grants=[r for r in resources if r["type"].endswith("/roleAssignments")]
        assert hub["properties"]["partitionCount"]==1 and hub["properties"]["retentionDescription"]["retentionTimeInHours"]==168
        assert len(grants)==2 and all(hub["id"] in g["id"] for g in grants)
    print("Both native capture topics have one partition and scoped sender/receiver roles.")
