"""Evaluate zonal, single-region and dual-hub deployment bindings and tunnel routing policies."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from mesh import compile_mesh


def load(name):
    return json.loads((ROOT / name).read_text())


def snapshot(cli, folder, profile, bad=False):
    params = folder / "config.bicepparam"
    params.write_text(
        "using './main.json'\nparam region = json('" + json.dumps(profile) + "')\n",
        encoding="utf-8",
    )
    result = subprocess.run(
        [
            cli,
            "snapshot",
            str(params),
            "--mode",
            "overwrite",
            "--subscription-id",
            "00000000-0000-0000-0000-000000000001",
            "--resource-group",
            "edges",
            "--location",
            profile["region"],
        ],
        text=True,
        capture_output=True,
    )
    if result.returncode:
        assert (
            bad and "Use two separate zonal edges" in result.stdout + result.stderr
        ), (result.stdout + result.stderr)
        return
    obj = json.loads(
        params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    if bad:
        assert "Use two separate zonal edges" in json.dumps(obj), obj["diagnostics"]
        return
    assert not obj["diagnostics"], obj["diagnostics"]
    return obj["predictedResources"]


def verify(rows, profile):
    def select(kind):
        return [r for r in rows if r["type"].lower() == kind.lower()]

    def one(kind, name):
        (row,) = [r for r in select(kind) if r["name"].split("/")[-1] == name]
        return row

    n = "Microsoft.Network/"
    peers = select(n + "virtualHubs/bgpConnections")
    assert {r["properties"]["peerIp"] for r in peers} == {
        s["routerIp"] for s in profile["nodes"].values()
    }
    assert all(
        r["id"].lower().startswith(profile["routeServerId"].lower() + "/")
        and int(r["properties"]["peerAsn"]) == profile["asn"]
        for r in peers
    )
    grants = select("Microsoft.Authorization/roleAssignments")
    for label, edge in profile["nodes"].items():
        name = profile["name"] + "-" + label
        vm = one("Microsoft.Compute/virtualMachines", name)
        nic = one(n + "networkInterfaces", name)
        sg = one(n + "networkSecurityGroups", name)
        assert (
            vm["zones"] == [edge["zone"]]
            and vm["properties"]["storageProfile"]["imageReference"]["id"]
            == profile["galleryImageId"]
        )
        assert (
            vm["properties"]["networkProfile"]["networkInterfaces"][0]["id"]
            == nic["id"]
        )
        assert (
            nic["properties"]["enableIPForwarding"]
            and nic["properties"]["networkSecurityGroup"]["id"] == sg["id"]
        )
        (ip,) = nic["properties"]["ipConfigurations"]
        assert (
            ip["properties"]["privateIPAddress"] == edge["routerIp"]
            and ip["properties"]["subnet"]["id"] == profile["subnetId"]
        )
        if "underlayIpId" in edge:
            assert ip["properties"]["publicIPAddress"]["id"] == edge["underlayIpId"]
        else:
            assert one(n + "publicIPAddresses", name + "-udp")["zones"] == [
                edge["zone"]
            ]
        acl = {
            rule["name"]: rule["properties"]
            for rule in sg["properties"]["securityRules"]
        }
        assert (
            acl["azure-bgp"]["destinationPortRange"] == "179"
            and acl["deny-other-inbound"]["access"] == "Deny"
        )
        assert (
            acl["forward-spoke-traffic"]["destinationAddressPrefixes"]
            == profile["remotePrefixes"]
        )
        for t in edge["tunnels"]:
            rule = acl["overlay-" + t["name"]]
            assert (
                rule["sourceAddressPrefix"] == t["listen_from"]
                and int(rule["destinationPortRange"]) == t["listen_port"]
            )
            expected = (
                profile["vaultId"] + "/secrets/" + t["secret_uri"].rsplit("/", 1)[-1]
            )
            assert any(
                r["id"].lower().startswith(expected.lower() + "/") for r in grants
            )
        assert any(
            r["id"].startswith(vm["id"] + "/")
            and r["properties"]["workspaceId"] == profile["workspaceId"]
            for r in select("Microsoft.Insights/diagnosticSettings")
        )


def check_base_binding(cli, folder):
    subprocess.run(
        [
            cli,
            "build",
            str(ROOT.parent / "bicep/main.bicep"),
            "--outfile",
            str(folder / "base.json"),
        ],
        check=True,
    )
    params = folder / "base.bicepparam"
    params.write_text("using './base.json'\n", encoding="utf-8")
    subprocess.run(
        [
            cli,
            "snapshot",
            str(params),
            "--mode",
            "overwrite",
            "--subscription-id",
            "00000000-0000-0000-0000-000000000001",
            "--resource-group",
            "base",
            "--location",
            "eastus2",
        ],
        check=True,
        capture_output=True,
    )
    data = json.loads(
        params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    assert not data["diagnostics"], data["diagnostics"]
    rows = data["predictedResources"]

    def get(kind):
        (value,) = [r for r in rows if r["type"] == "Microsoft.Network/" + kind]
        return value

    ip = get("virtualHubs/ipConfigurations")
    assert ip["id"].startswith(get("virtualHubs")["id"] + "/ipConfigurations/")
    assert ip["properties"]["publicIPAddress"]["id"] == get("publicIPAddresses")["id"]
    assert (
        ip["properties"]["subnet"]["id"]
        == get("virtualNetworks")["id"] + "/subnets/RouteServerSubnet"
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    east, west, links = (
        load("region.example.json"),
        load("west-region.example.json"),
        load("hub-links.example.json"),
    )
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        check_base_binding(cli, folder)
        subprocess.run(
            [
                cli,
                "build",
                str(ROOT / "bicep/main.bicep"),
                "--outfile",
                str(folder / "main.json"),
            ],
            check=True,
        )
        verify(snapshot(cli, folder, east), east)
        pair = compile_mesh(east, west, links)
        for side, opposite in (("east", "west"), ("west", "east")):
            profile = pair[side]
            verify(snapshot(cli, folder, profile), profile)
            for name, node in profile["nodes"].items():
                tunnel = node["tunnels"][-1]
                remote = pair[opposite]["nodes"][name]["tunnels"][-1]
                assert (
                    tunnel["peer_ip"] == remote["address"].split("/")[0]
                    and tunnel["receive"] == remote["send"]
                )
        snapshot(cli, folder, dict(east, asn=65515), bad=True)
    print("Zonal NVA pair and reciprocal two-region mesh profiles passed.")
