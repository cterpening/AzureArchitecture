"""Evaluate the target graph and the cross-resource-group hub return peering."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROFILE = json.loads((ROOT / "oracle/target.example.json").read_text(encoding="utf-8"))


def run(binary, folder, profile, expect_error=False):
    params = folder / "test.bicepparam"
    params.write_text(
        "using './main.json'\n"
        + (f"param oracleTarget = json('{json.dumps(profile)}')\n" if profile else ""),
        encoding="utf-8",
    )
    cmd = [
        binary,
        "snapshot",
        str(params),
        "--mode",
        "overwrite",
        "--subscription-id",
        "00000000-0000-0000-0000-000000000001",
        "--resource-group",
        "rg-migrate",
        "--location",
        "eastus2",
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if expect_error:
        evidence = (
            proc.stdout + proc.stderr
            if proc.returncode
            else params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
        )
        assert "explicit gallery image version" in evidence, evidence[:500]
        return
    assert proc.returncode == 0, proc.stderr
    snap = json.loads(
        params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    assert not snap["diagnostics"], snap["diagnostics"]
    return snap["predictedResources"]


def verify(binary):
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        subprocess.run(
            [
                binary,
                "build",
                str(ROOT / "bicep/main.bicep"),
                "--outfile",
                str(folder / "main.json"),
            ],
            check=True,
        )
        baseline = run(binary, folder, None)
        assert not any(
            r["type"].lower() == "microsoft.compute/virtualmachines" for r in baseline
        )
        graph = run(binary, folder, PROFILE)

        def of(type_name):
            return [r for r in graph if r["type"].lower() == type_name.lower()]

        (vm,) = of("Microsoft.Compute/virtualMachines")
        props = vm["properties"]
        assert (
            vm["zones"] == [PROFILE["zone"]]
            and props["storageProfile"]["imageReference"]["id"] == PROFILE["imageId"]
        )
        assert props["osProfile"]["linuxConfiguration"]["disablePasswordAuthentication"]
        assert [
            (d["lun"], d["caching"]) for d in props["storageProfile"]["dataDisks"]
        ] == [(0, "None"), (1, "None")]
        disks = of("Microsoft.Compute/disks")
        assert {d["properties"]["diskSizeGB"] for d in disks} == {
            PROFILE["dataDiskGiB"],
            PROFILE["recoveryDiskGiB"],
        }
        (vnet,) = of("Microsoft.Network/virtualNetworks")
        (nic,) = of("Microsoft.Network/networkInterfaces")
        (ip,) = nic["properties"]["ipConfigurations"]
        assert (
            ip["properties"]["privateIPAddress"] == PROFILE["targetAddress"]
            and "publicIPAddress" not in ip["properties"]
        )
        (rt,) = of("Microsoft.Network/routeTables")
        (route,) = rt["properties"]["routes"]
        assert route["properties"] == dict(
            addressPrefix=PROFILE["sourceCidr"],
            nextHopType="VirtualAppliance",
            nextHopIpAddress=PROFILE["hubApplianceIp"],
        )
        assert (
            vnet["properties"]["subnets"][0]["properties"]["routeTable"]["id"]
            == rt["id"]
        )
        peers = of("Microsoft.Network/virtualNetworks/virtualNetworkPeerings")
        assert len(peers) == 2 and all(
            p["properties"]["allowForwardedTraffic"] for p in peers
        )
        assert any(
            p["properties"]["remoteVirtualNetwork"]["id"] == vnet["id"] for p in peers
        )
        (nsg,) = of("Microsoft.Network/networkSecurityGroups")
        rules = {r["name"]: r["properties"] for r in nsg["properties"]["securityRules"]}
        assert rules["listener"]["sourceAddressPrefix"] == PROFILE[
            "sourceCidr"
        ] and rules["listener"]["destinationPortRange"] == str(PROFILE["listenerPort"])
        assert (
            rules["admin"]["sourceAddressPrefix"] == PROFILE["managementCidr"]
            and rules["deny"]["access"] == "Deny"
        )
        run(
            binary,
            folder,
            dict(PROFILE, imageId=PROFILE["imageId"].rsplit("/", 1)[0] + "/latest"),
            True,
        )
        print("Default, private standby target and rejected mutable image passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
