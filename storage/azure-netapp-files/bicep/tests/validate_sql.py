"""Evaluate opt-in SQL Server SMB shares and the unchanged default."""
import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

BICEP = Path(__file__).resolve().parents[1]

def check(cli):
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        for src in BICEP.glob("*.bicep"):
            shutil.copy2(src, work)
        example = (BICEP / "sql-server-example.bicepparam").read_text()
        for name, content in [("default", "using './main.bicep'"), ("sql", example)]:
            param = work / f"{name}.bicepparam"
            param.write_text(content)
            subprocess.run([cli, "snapshot", str(param), "--mode", "overwrite", "--subscription-id",
                            "00000000-0000-0000-0000-000000000001", "--resource-group", "rg-test"], check=True)
            plan = json.loads(param.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            volumes = [r for r in plan["predictedResources"] if r["type"].endswith("/volumes")]
            assert len(volumes) == (1 if name == "default" else 3)
            sql = {r["name"].split("/")[-1]: r for r in volumes if r["properties"]["protocolTypes"] == ["CIFS"]}
            if name == "default":
                assert not sql
                continue
            assert sql.keys() == {"ledger-data", "ledger-log"}
            for label, gib in [("ledger-data", 512), ("ledger-log", 128)]:
                v = sql[label]
                props = v["properties"]
                assert "/resourceGroups/rg-sql-storage/" in v["id"] and f"/netAppAccounts/anf-sql/capacityPools/premium/volumes/{label}" in v["id"]
                assert v["zones"] == ["1"] and v["location"] == "eastus2"
                assert props["creationToken"] == label and props["usageThreshold"] == gib * 1024**3
                assert props["smbContinuouslyAvailable"] and props["securityStyle"] == "ntfs"
                assert props["subnetId"].endswith("/virtualNetworks/database/subnets/anf")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
    print("Default and SQL Server SMB snapshots passed.")
