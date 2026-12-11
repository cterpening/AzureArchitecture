"""Evaluate deployed SMB resource IDs and replication schedules without Azure."""
from pathlib import Path
import argparse
import json
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1] / "bicep"
WORKSPACE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/ops"

def check(cli):
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        for source in ROOT.glob("*.bicep*"):
            shutil.copy2(source, work)
        sample = (work / "example.bicepparam").read_text()
        for title, options, quota, schedule in [
            ("default", "", 100, "_10minutely"),
            ("daily", "param quotaGiB = 256\nparam replicationSchedule = 'daily'\n", 256, "daily"),
            ("metrics", f"param logAnalyticsWorkspaceId = '{WORKSPACE}'\nparam tags = {{ Owner: 'file-services', Project: 'recovery' }}\n", 100, "_10minutely"),
        ]:
            params = work / f"{title}.bicepparam"
            params.write_text(sample + "\n" + options)
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--subscription-id",
                            "00000000-0000-0000-0000-000000000001"], check=True)
            snapshot = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not snapshot["diagnostics"], snapshot["diagnostics"]
            rows = snapshot["predictedResources"]
            volumes = [r for r in rows if r["type"].endswith("/capacityPools/volumes")]
            settings = [r for r in rows if r["type"].lower() == "microsoft.insights/diagnosticsettings"]
            assert len(volumes) == 2 and len(settings) == (2 if title == "metrics" else 0)
            assert len(rows) == len(volumes) + len(settings)
            if settings:
                assert {s["id"].rsplit("/providers/", 1)[0].lower() for s in settings} == {v["id"].lower() for v in volumes}
                for setting in settings:
                    assert setting["properties"]["workspaceId"] == WORKSPACE
                    assert setting["properties"]["metrics"] == [{"category": "AllMetrics", "enabled": True}]
            by_region = {row["location"]: row for row in volumes}
            src, dst = by_region["eastus"], by_region["westus2"]
            for row, label, network in [(src,"primary","east"), (dst,"secondary","west")]:
                props = row["properties"]
                tags = {"Environment": "dev", "Workload": "enterprise", "ManagedBy": "Bicep",
                        "Owner": "platform-team", "CostCenter": "CC-000", "DataClassification": "Internal"}
                if title == "metrics":
                    tags.update(Owner="file-services", Project="recovery")
                assert row["tags"] == tags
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
    print("Three SMB replication snapshots passed.")
