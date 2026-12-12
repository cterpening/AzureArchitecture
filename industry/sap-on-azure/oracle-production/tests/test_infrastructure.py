"""Verify the actual VM, NIC and Oracle disk placement with an offline ARM snapshot."""

import argparse
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[2] / "scripts" / "avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]
BASE = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups"
ROLES = ("dispatcher", "application", "central", "database", "observer")


def run(cli):
    with tempfile.TemporaryDirectory() as tmp:
        template = Path(tmp) / "main.json"
        subprocess.run(
            [cli, "build", str(ROOT / "main.bicep"), "--outfile", str(template)],
            check=True,
        )
        profiles = {
            role: {
                "image_id": f"{BASE}/images/providers/Microsoft.Compute/galleries/sap/images/{role}/versions/2.0.1",
                "size": "Standard_E32ds_v5"
                if role == "database"
                else "Standard_D8s_v5",
            }
            for role in ROLES
        }
        subnet = BASE + "/net/providers/Microsoft.Network/virtualNetworks/sap/subnets/"
        args = dict(
            prefix="prd",
            appSubnetId=subnet + "app",
            databaseSubnetId=subnet + "db",
            observerSubnetId=subnet + "observer",
            profiles=profiles,
            sshPublicKey="local-snapshot-public-key",
            diskGiB=dict(data=1024, redo_a=128, redo_b=128, recovery=2048),
            logAnalyticsWorkspaceId=BASE
            + "/ops/providers/Microsoft.OperationalInsights/workspaces/log",
        )
        state = snapshot(cli, template, args, "productive")["predictedResources"]
        resources = {r["id"].lower(): r for r in state}
        hosts = [
            r for r in state if r["type"].lower() == "microsoft.compute/virtualmachines"
        ]
        assert len(hosts) == 10
        used = set()
        for role in ROLES:
            pair = [h for h in hosts if h["tags"]["SAPRole"] == role]
            assert len(pair) == 2 and {h["zones"][0] for h in pair} == {"1", "2"}
            for host in pair:
                props = host["properties"]
                assert (
                    props["storageProfile"]["imageReference"]["id"]
                    == profiles[role]["image_id"]
                )
                nic = resources[
                    props["networkProfile"]["networkInterfaces"][0]["id"].lower()
                ]
                config = nic["properties"]["ipConfigurations"][0]["properties"]
                assert config["subnet"]["id"] == subnet + {
                    "database": "db",
                    "observer": "observer",
                }.get(role, "app")
                assert "publicIPAddress" not in config
                disks = props["storageProfile"]["dataDisks"]
                if role != "database":
                    assert not disks
                    continue
                assert {d["lun"] for d in disks} == {0, 1, 2, 3}
                for d in disks:
                    rid = d["managedDisk"]["id"].lower()
                    disk = resources[rid]
                    label = disk["tags"]["OracleDisk"]
                    assert (
                        rid not in used
                        and disk["zones"] == host["zones"]
                        and disk["properties"]["diskSizeGB"] == args["diskGiB"][label]
                    )
                    assert d["caching"] == "None" and d["createOption"] == "Attach"
                    used.add(rid)
        assert len(used) == 8
        assert (
            len(
                [
                    r
                    for r in state
                    if r["type"].lower() == "microsoft.insights/diagnosticsettings"
                ]
            )
            == 10
        )
        for changes, message in (
            ({"zones": ["1", "1"]}, "two distinct"),
            ({"observerSubnetId": args["databaseSubnetId"]}, "separate application"),
            (
                {
                    "profiles": {
                        **profiles,
                        "database": {
                            **profiles["database"],
                            "image_id": profiles["database"]["image_id"].rsplit("/", 1)[
                                0
                            ]
                            + "/latest",
                        },
                    }
                },
                "immutable gallery",
            ),
        ):
            try:
                snapshot(cli, template, {**args, **changes}, "invalid")
            except (ValueError, RuntimeError) as exc:
                assert message in str(exc), exc
            else:
                raise AssertionError("Invalid availability/image input was accepted.")
        print(
            "Ten private hosts, eight distinct Oracle disks, two zones, separate observers and per-VM metrics verified."
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    run(parser.parse_args().bicep)
