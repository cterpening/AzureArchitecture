"""Compile and snapshot the same Windows landscape used in the Terraform plans."""

import argparse
import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT.parents[2] / "scripts/avm-bicep-batches"
sys.path.insert(0, str(TOOLS))
snapshot = runpy.run_path(str(TOOLS / "check.py"))["snapshot"]


def check(binary):
    site = json.loads((ROOT / "terraform/tests/site.json").read_text())
    layout = site["layout"]
    params = dict(
        prefix=site["prefix"],
        layout=layout,
        profiles=site["profiles"],
        adminUsername=site["admin_username"],
        adminPassword="SnapshotOnly-Valid1234",
        sqlDiskGiB=site["sql_disk_gib"],
        logAnalyticsWorkspaceId=site["log_analytics_workspace_id"],
    )
    with tempfile.TemporaryDirectory() as tmp:
        template = Path(tmp) / "main.json"
        subprocess.run(
            [
                binary,
                "build",
                str(ROOT / "bicep/main.bicep"),
                "--outfile",
                str(template),
            ],
            check=True,
        )
        result = snapshot(binary, template, params, "windows")
        resources = {r["id"].lower(): r for r in result["predictedResources"]}
        seen = {}
        for r in resources.values():
            if r["type"].lower() != "microsoft.compute/virtualmachines":
                continue
            tier = r["tags"]["SAPRole"]
            seen.setdefault(tier, []).extend(r["zones"])
            prop = r["properties"]
            assert (
                prop["storageProfile"]["imageReference"]["id"]
                == site["profiles"][tier]["image_id"]
            )
            assert prop["osProfile"]["windowsConfiguration"]["provisionVMAgent"]
            nic = resources[
                prop["networkProfile"]["networkInterfaces"][0]["id"].lower()
            ]
            net = nic["properties"]["ipConfigurations"][0]["properties"]
            assert (
                net["subnet"]["id"]
                == layout["db_subnet_id" if tier == "sql" else "app_subnet_id"]
            )
            assert "publicIPAddress" not in net
            pools = net.get("loadBalancerBackendAddressPools", [])
            assert [pool["id"].split("/")[-1] for pool in pools] == (
                [] if tier == "app" else [tier]
            )
            disks = prop["storageProfile"]["dataDisks"]
            assert [(d["lun"], d["caching"], d["diskSizeGB"]) for d in disks] == (
                [(0, "ReadOnly", 512), (1, "None", 128)] if tier == "sql" else []
            )
        assert set(seen) == {"central", "app", "sql"} and all(
            sorted(z) == ["1", "2"] for z in seen.values()
        )
        listeners = {}
        for r in resources.values():
            if r["type"].lower() != "microsoft.network/loadbalancers":
                continue
            p = r["properties"]
            fronts = {v["name"]: v["properties"] for v in p["frontendIPConfigurations"]}
            probes = {v["name"]: v["properties"]["port"] for v in p["probes"]}
            for rule in p["loadBalancingRules"]:
                name, binding = rule["name"], rule["properties"]
                assert binding["probe"]["id"].endswith("/probes/" + name)
                assert binding["frontendIPConfiguration"]["id"].endswith("/" + name)
                assert binding["backendAddressPool"]["id"].endswith(
                    "/" + ("sql" if name == "sql" else "central")
                )
                assert (
                    fronts[name]["privateIPAddress"] == layout[name + "_ip"]
                    and binding["enableFloatingIP"]
                )
                listeners[name] = (
                    probes[name],
                    binding["protocol"],
                    binding["backendPort"],
                )
        assert listeners == {
            "ascs": (62000, "All", 0),
            "ers": (62001, "All", 0),
            "sql": (59999, "Tcp", 1433),
        }
        for changes in (
            {"zones": ["1", "1"]},
            {"db_subnet_id": layout["app_subnet_id"]},
            {"ers_ip": layout["ascs_ip"]},
        ):
            try:
                snapshot(
                    binary,
                    template,
                    {**params, "layout": layout | changes},
                    "invalid_windows",
                )
            except (ValueError, RuntimeError) as error:
                assert "Use distinct subnets" in str(error)
            else:
                raise AssertionError(f"Invalid layout accepted: {changes}")
        sql = site["profiles"]["sql"]
        unpinned = {**sql, "image_id": sql["image_id"].rsplit("/", 1)[0] + "/latest"}
        try:
            snapshot(
                binary,
                template,
                {**params, "profiles": site["profiles"] | {"sql": unpinned}},
                "unpinned_sql",
            )
        except (ValueError, RuntimeError) as error:
            assert "immutable gallery image" in str(error)
        else:
            raise AssertionError("Accepted a floating Windows SQL image")
    print(
        "Six Windows guests, three floating listeners, four SQL disks and three rejected placements verified."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    check(parser.parse_args().bicep)
