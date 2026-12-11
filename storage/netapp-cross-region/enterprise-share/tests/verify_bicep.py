"""Evaluate deployed SMB resource IDs and replication schedules without Azure."""
from pathlib import Path
import argparse
import json
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1] / "bicep"

def check(cli):
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        for source in ROOT.glob("*.bicep*"):
            shutil.copy2(source, work)
        sample = (work / "example.bicepparam").read_text()
        for title, options, quota, schedule in [
            ("default", "", 100, "_10minutely"),
            ("daily", "param quotaGiB = 256\nparam replicationSchedule = 'daily'\n", 256, "daily"),
        ]:
            params = work / f"{title}.bicepparam"
            params.write_text(sample + "\n" + options)
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--subscription-id",
                            "00000000-0000-0000-0000-000000000001"], check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            rows = snapshot["predictedResources"]
            assert len(rows) == 2 and all(row["type"].endswith("/capacityPools/volumes") for row in rows)
            by_region = {row["location"]: row for row in rows}
            src, dst = by_region["eastus"], by_region["westus2"]
            for row, label, network in [(src,"primary","east"), (dst,"secondary","west")]:
                props = row["properties"]
                assert f"/resourceGroups/rg-{label}/" in row["id"]
                assert props["usageThreshold"] == quota * 1024**3 and props["protocolTypes"] == ["CIFS"]
                assert props["securityStyle"] == "ntfs"
                assert props["creationToken"] == f"enterprise-{label}"
                assert props["subnetId"].endswith(f"/virtualNetworks/{network}/subnets/anf")
            assert "dataProtection" not in src["properties"] and dst["properties"]["volumeType"] == "DataProtection"
            assert dst["properties"]["dataProtection"]["replication"] == {
                "endpointType":"dst", "remoteVolumeResourceId":src["id"], "replicationSchedule":schedule,
            }

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
    print("Two SMB replication snapshots passed.")
