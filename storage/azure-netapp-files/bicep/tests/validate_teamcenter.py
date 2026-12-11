"""Verify the FSC primary and cross-zone replica in both Bicep variants."""
import argparse
import json
import subprocess
from database_snapshot import BICEP, entry_directory


def check(cli, variant):
    example = (BICEP / "teamcenter-example.bicepparam").read_text()
    with entry_directory(variant) as work:
        for name, content in (("baseline", "using './main.bicep'"), ("enabled", example),
                              ("invalid", example.replace("replicaZone: '2'", "replicaZone: '1'"))):
            param = work / (name + ".bicepparam")
            param.write_text(content)
            result = subprocess.run([cli, "snapshot", str(param), "--mode", "overwrite", "--resource-group", "rg-test",
                                     "--subscription-id", "00000000-0000-0000-0000-000000000001"],
                                    text=True, capture_output=True)
            output = param.with_suffix(".snapshot.json")
            plan = json.loads(output.read_text(encoding="utf-8-sig")) if output.exists() else {}
            if name == "invalid":
                assert "Use distinct availability zones" in (str(plan.get("diagnostics")) + result.stderr)
                continue
            assert result.returncode == 0 and not plan["diagnostics"], (result.stderr, plan)
            rows = [r for r in plan["predictedResources"] if "/netAppAccounts/anf-fsc/" in r["id"]]
            if name == "baseline":
                assert not rows
                continue
            by_suffix = {r["name"].split("/")[-1]: r for r in rows}
            assert set(by_suffix) == {"cad-primary", "cad-replica"}
            src, dst = by_suffix["cad-primary"], by_suffix["cad-replica"]
            for row, pool, zone in [(src, "fsc", "1"), (dst, "drpool", "2")]:
                props = row["properties"]
                assert row["zones"] == [zone] and row["location"] == "eastus2" and "/resourceGroups/rg-teamcenter/" in row["id"]
                assert f"/capacityPools/{pool}/" in row["id"] and row["id"].endswith("/" + props["creationToken"])
                assert props["usageThreshold"] == 1024**4 and props["securityStyle"] == "ntfs" and props["protocolTypes"] == ["CIFS"]
                assert props["smbEncryption"] and props["subnetId"].endswith("/virtualNetworks/plm/subnets/netapp")
                assert set(row["tags"]) == {"Environment", "Workload", "ManagedBy", "Owner", "CostCenter", "DataClassification"}
            assert dst["properties"]["volumeType"] == "DataProtection"
            assert dst["properties"]["dataProtection"]["replication"] == {
                "endpointType": "dst", "remoteVolumeResourceId": src["id"], "replicationSchedule": "_10minutely",
            }


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    for entry in ("bicep", "AVM_Bicep"):
        check(args.bicep, entry)
    print("Six Teamcenter Bicep cases passed.")
