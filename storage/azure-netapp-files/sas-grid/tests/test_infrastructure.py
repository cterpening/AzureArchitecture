"""Check native and AVM Bicep snapshots using the actual SASDATA profile."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

SAS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SAS.parent / "bicep" / "tests"))
from database_snapshot import entry_directory


def run(cli):
    template = (SAS / "sasdata.bicepparam").read_text().replace("../bicep/main.bicep", "./main.bicep")
    for variant in ("bicep", "AVM_Bicep"):
        with entry_directory(variant) as work:
            params=work/"profile.bicepparam"
            params.write_text(template)
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-sas",
                            "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            snapshot=json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"]
            resources=snapshot["predictedResources"]
            pool,=[r["properties"] for r in resources if r["type"].lower().endswith("netappaccounts/capacitypools")]
            volume,=[r["properties"] for r in resources if r["type"].lower().endswith("capacitypools/volumes")]
            assert pool["serviceLevel"] == volume["serviceLevel"] == "Ultra" and pool["size"] == 4 * 1024**4
            assert volume["protocolTypes"] == ["NFSv3"] and volume["usageThreshold"] == 2 * 1024**4
            rule,=volume["exportPolicy"]["rules"]
            assert rule["allowedClients"] == "10.10.2.0/28" and rule["unixReadWrite"] and rule["nfsv3"] and not rule["hasRootAccess"]
            print(variant, "SASDATA export and Ultra pool matched")

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    run(parser.parse_args().bicep)
