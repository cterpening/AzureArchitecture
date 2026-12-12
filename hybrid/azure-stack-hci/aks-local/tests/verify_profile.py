"""Evaluate Azure Local site inventory, ARM graph and default, enabled and invalid target profiles."""
import argparse
import copy
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from check_site import check
from release import render

SUB = "00000000-0000-0000-0000-000000000001"
BASE = f"/subscriptions/{SUB}/resourceGroups/site/providers/"
CUSTOM = BASE + "Microsoft.ExtendedLocation/customLocations/east"
NETWORK = BASE + "Microsoft.AzureStackHCI/logicalNetworks/aks"


def site_checks():
    custom = {"type": "Microsoft.ExtendedLocation/customLocations", "id": CUSTOM,
              "properties": {"provisioningState": "Succeeded"}}
    network = {"type": "Microsoft.AzureStackHCI/logicalNetworks", "id": NETWORK,
               "extendedLocation": {"name": CUSTOM}, "properties": {"provisioningState": "Succeeded",
               "subnets": [{"properties": {"addressPrefix": "10.42.0.0/24", "ipAllocationMethod": "Static"}}]}}
    assert check(custom, network, "10.42.0.70", ["10.42.0.20"])["prefix"] == "10.42.0.0/24"
    for mode in ("wrong site", "dynamic", "outside", "reserved"):
        candidate = copy.deepcopy(network)
        if mode == "wrong site":
            candidate["extendedLocation"]["name"] += "-next"
        if mode == "dynamic":
            candidate["properties"]["subnets"][0]["properties"]["ipAllocationMethod"] = "Dynamic"
        try:
            check(custom, candidate, "10.42.1.70" if mode == "outside" else "10.42.0.70",
                  ["10.42.0.64/28"] if mode == "reserved" else [])
        except ValueError:
            continue
        raise AssertionError(mode)
    try:
        render("registry.example/receipts:latest")
    except ValueError:
        return
    raise AssertionError("An unpinned release was accepted")


def verify(cli):
    site_checks()
    baseline = "using './main.bicep'\nparam projectName = 'edge'\nparam resourceSuffix = 'abc123'\n"
    enabled = baseline + f"""param aksLocal = {{
  clusterName: 'east-workloads'
  customLocationId: '{CUSTOM}'
  logicalNetworkId: '{NETWORK}'
  controlPlaneIP: '10.42.0.70'
  kubernetesVersion: '1.34.4'
  vmSize: 'Standard_A4_v2'
  adminGroupId: '00000000-0000-0000-0000-000000000005'
  sshPublicKey: 'ssh-rsa fixture'
  repository: 'https://git.example/edge.git'
  branch: 'main'
  path: './release'
  gitSecret: 'site-git'
}}"""
    with tempfile.TemporaryDirectory() as scratch:
        root = Path(scratch)
        for source in (HERE.parent / "bicep").glob("*.bicep"):
            shutil.copy(source, root)
        output = subprocess.check_output([cli, "build", str(root / "aks-local.bicep"), "--stdout"], text=True)
        graph = json.loads(output)["resources"]
        assert "instance" in graph["extension"]["dependsOn"] and "extension" in graph["delivery"]["dependsOn"]
        for name, params, expected in (("default", baseline, None), ("enabled", enabled, None),
                                       ("network", enabled.replace("Microsoft.AzureStackHCI/logicalNetworks", "Microsoft.Network/virtualNetworks"), "logical network"),
                                       ("version", enabled.replace("1.34.4", "latest"), "Kubernetes version")):
            file = root / (name + ".bicepparam")
            file.write_text(params)
            result = subprocess.run([cli, "snapshot", str(file), "--mode", "overwrite", "--resource-group", "site",
                                     "--subscription-id", SUB], capture_output=True, text=True)
            plan_file = file.with_suffix(".snapshot.json")
            plan = json.loads(plan_file.read_text(encoding="utf-8-sig")) if plan_file.exists() else {}
            if expected:
                assert expected in result.stderr + str(plan.get("diagnostics")), (name, result.stderr, plan.get("diagnostics"))
                continue
            assert result.returncode == 0 and not plan["diagnostics"], (name, result.stderr, plan.get("diagnostics"))
            rows = [row for row in plan["predictedResources"] if "/connectedclusters/" in row["id"].lower()]
            if name == "default":
                assert not rows
                continue
            assert len(rows) == 4
            arc, = [row for row in rows if row["name"] == "east-workloads"]
            assert arc["kind"] == "ProvisionedCluster" and arc["identity"]["type"] == "SystemAssigned"
            instance, = [row for row in rows if "hybridcontainerservice" in row["id"].lower()]
            assert instance["extendedLocation"]["name"] == CUSTOM
            props = instance["properties"]
            assert props["controlPlane"]["controlPlaneEndpoint"]["hostIP"] == "10.42.0.70"
            assert props["controlPlane"]["count"] == 3 and props["agentPoolProfiles"][0]["nodeLabels"] == {"workload": "edge"}
            assert props["cloudProviderProfile"]["infraNetworkProfile"]["vnetSubnetIds"] == [NETWORK]
            flux, = [row for row in rows if "fluxconfigurations" in row["id"].lower()]
            props = flux["properties"]
            assert props["scope"] == "namespace" and props["namespace"] == "edge-receipts"
            assert props["gitRepository"]["localAuthRef"] == "site-git" and props["kustomizations"]["receipts"]["path"] == "./release"
    print("Four ARM snapshots, deployment ordering, site prerequisites and immutable image checks passed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    verify(parser.parse_args().bicep)
