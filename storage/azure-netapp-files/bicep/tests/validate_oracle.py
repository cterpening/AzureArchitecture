"""Check the Oracle layout in the baseline, initialization and steady-state deployments."""
import argparse
import json
import subprocess

from database_snapshot import BICEP, entry_directory
SIZES = {"ora-data1": (1024, 128), "ora-log": (256, 32), "ora-log-mirror": (256, 32), "ora-backup": (1024, 64)}

def check(cli, variant):
    with entry_directory(variant) as work:
        example = (BICEP / "oracle-example.bicepparam").read_text()
        for mode, text in [("baseline", "using './main.bicep'"), ("ready", example),
                           ("bootstrap", example.replace("sid: 'OR1'", "sid: 'OR1'\n  bootstrapRoot: true"))]:
            params = work / f"{mode}.bicepparam"
            params.write_text(text, encoding="utf-8")
            subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "rg-test",
                            "--subscription-id", "00000000-0000-0000-0000-000000000001"], check=True)
            plan = json.loads(params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
            assert not plan["diagnostics"], plan["diagnostics"]
            groups = [r for r in plan["predictedResources"] if r["type"].endswith("/volumeGroups")]
            if mode == "baseline":
                assert not groups
                continue
            group, = groups
            pool, = [r for r in plan["predictedResources"] if r["id"].endswith("/capacityPools/oracle-or1")]
            assert pool["properties"]["qosType"] == "Manual" and pool["properties"]["size"] == 4 * 1024**4
            assert group["properties"]["groupMetaData"]["applicationType"] == "ORACLE"
            assert group["properties"]["groupMetaData"]["applicationIdentifier"] == "OR1"
            by_spec = {v["properties"]["volumeSpecName"]: v for v in group["properties"]["volumes"]}
            assert by_spec.keys() == SIZES.keys()
            for spec, (size, rate) in SIZES.items():
                vol = by_spec[spec]
                props = vol["properties"]
                assert vol["tags"] == pool["tags"] and set(vol["tags"]) == {
                    "Environment", "Workload", "ManagedBy", "Owner", "CostCenter", "DataClassification",
                }
                assert vol["zones"] == ["1"] and props["creationToken"] == f"or1-{spec}"
                assert props["capacityPoolResourceId"] == pool["id"] and props["subnetId"].endswith("/subnets/snet-netapp-netapp-dev")
                assert props["usageThreshold"] == size * 1024**3 and props["throughputMibps"] == rate and props["protocolTypes"] == ["NFSv3"]
                rule, = props["exportPolicy"]["rules"]
                assert rule["allowedClients"] == "10.10.2.10/32" and rule["unixReadWrite"] and rule["hasRootAccess"] == (mode == "bootstrap")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--variant", choices=("bicep", "AVM_Bicep"), default="bicep")
    args = parser.parse_args()
    check(args.bicep, args.variant)
    print(f"Three Oracle layout snapshots passed for {args.variant}.")
