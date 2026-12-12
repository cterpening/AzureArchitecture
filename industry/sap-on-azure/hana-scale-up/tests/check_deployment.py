"""Verify native and AVM Bicep resource graphs for the active/passive SAP HANA deployment."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
KEY = (ROOT.parents[2] / "scripts/fixtures/terraform-test.pub").read_text().strip()
SUB = "22222222-2222-2222-2222-222222222222"


def check(cli, work, variant):
    compiled = work / (variant + ".json")
    subprocess.run(
        [
            cli,
            "build",
            str(ROOT.parent / variant / "main.bicep"),
            "--outfile",
            str(compiled),
        ],
        check=True,
    )

    def deploy(enabled=True, single=False):
        values = {
            "projectName": "sapprd",
            "environment": "prod",
            "sapSid": "PRD",
            "adminSshPublicKey": KEY,
            "fenceHana": enabled,
            "enableHa": not single,
            "siteCode": "pr",
            "hanaVmSize": "Standard_M64s",
        }
        (work / "case.json").write_text(json.dumps(values))
        params = work / "case.bicepparam"
        params.write_text(
            f"using './{compiled.name}'\n"
            + "".join(
                f"param {k} = loadJsonContent('./case.json').{k}\n" for k in values
            )
        )
        proc = subprocess.run(
            [
                cli,
                "snapshot",
                str(params),
                "--mode",
                "overwrite",
                "--subscription-id",
                SUB,
                "--location",
                "eastus2",
            ],
            capture_output=True,
            text=True,
        )
        if enabled and single:
            assert proc.returncode, "Accepted fenced HANA without a peer"
            return
        assert proc.returncode == 0, proc.stderr + proc.stdout
        result = json.loads(
            (work / "case.snapshot.json").read_text(encoding="utf-8-sig")
        )
        assert not result["diagnostics"], result["diagnostics"]
        return result["predictedResources"]

    def resources(graph, kind):
        return [r for r in graph if r["type"].lower() == kind.lower()]

    graph = deploy()
    vms = [
        r
        for r in resources(graph, "Microsoft.Compute/virtualMachines")
        if r["name"].startswith("vm-hana-")
    ]
    assert len(vms) == 2 and all(
        vm["identity"]["type"] == "SystemAssigned"
        and vm["properties"]["hardwareProfile"]["vmSize"] == "Standard_M64s"
        for vm in vms
    )
    assert {vm["properties"]["osProfile"]["computerName"] for vm in vms} == {
        "hana-prd-0pr",
        "hana-prd-1pr",
    }
    for vm in vms:
        assert [d["lun"] for d in vm["properties"]["storageProfile"]["dataDisks"]] == [
            0,
            1,
            2,
            3,
        ]
    power, reader = sorted(
        resources(graph, "Microsoft.Authorization/roleDefinitions"),
        key=lambda r: len(r["properties"]["permissions"][0]["actions"]),
        reverse=True,
    )
    assert set(power["properties"]["permissions"][0]["actions"]) == {
        "Microsoft.Compute/virtualMachines/read",
        "Microsoft.Compute/virtualMachines/instanceView/read",
        "Microsoft.Compute/virtualMachines/powerOff/action",
        "Microsoft.Compute/virtualMachines/start/action",
    }
    assert all(
        s.endswith("/read") for s in reader["properties"]["permissions"][0]["actions"]
    )
    grants = resources(graph, "Microsoft.Authorization/roleAssignments")
    writable = [
        r
        for r in grants
        if r["properties"]["roleDefinitionId"].lower() == power["id"].lower()
    ]
    assert len(grants) == 4 and len(writable) == 2
    for i, vm in enumerate(vms):
        grant = next(
            r
            for r in writable
            if vm["id"].lower() in r["properties"]["principalId"].lower()
        )
        assert (
            grant["id"]
            .lower()
            .startswith("[extensionresourceid('" + vms[1 - i]["id"].lower() + "',")
        )
    lb = next(
        r
        for r in resources(graph, "Microsoft.Network/loadBalancers")
        if r["name"].startswith("ilb-hana")
    )
    assert (
        lb["properties"]["probes"][0]["properties"]["port"] == 62500
        and lb["properties"]["loadBalancingRules"][0]["properties"]["enableFloatingIP"]
    )
    nsg = next(
        r
        for r in resources(graph, "Microsoft.Network/networkSecurityGroups")
        if r["name"].startswith("nsg-db")
    )
    rules = {r["name"]: r["properties"] for r in nsg["properties"]["securityRules"]}
    assert rules["landscape-hana-probe"][
        "sourceAddressPrefix"
    ] == "AzureLoadBalancer" and rules["landscape-hana-probe"][
        "destinationPortRanges"
    ] == ["62500"]
    assert (
        rules["landscape-hana-cluster"]["destinationPortRanges"] == ["5405"]
        and rules["landscape-hana-cluster"]["protocol"] == "Udp"
    )
    standalone = deploy(False)
    assert not resources(standalone, "Microsoft.Authorization/roleAssignments")
    deploy(True, True)
    print(
        variant
        + ": verified peer-only power, group discovery, SID/hostname, HANA data/log/shared/backup LUNs, floating IP and matching probe; single-node fencing rejected."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as path:
        for name in ("bicep", "AVM_Bicep"):
            check(args.bicep, Path(path), name)
