"""Compare the original and AVM Hub-spoke Bicep deployments with local ARM snapshots."""

import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


VARIANT = Path(__file__).resolve().parents[1]
ORIGINAL = VARIANT.parent / "bicep"
VNET = "Microsoft.Network/virtualNetworks"
SUBNET = VNET + "/subnets"


def cli(binary, *args):
    result = subprocess.run([binary, *map(str, args)], capture_output=True, text=True)
    if result.returncode or "warning" in result.stderr.lower():
        raise RuntimeError(result.stderr or result.stdout)


def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def compile_starter(binary, source, directory):
    directory.mkdir()
    shutil.copyfile(source.parent / "direct-peering.bicep", directory.parent / "direct-peering.bicep")
    for bicep in source.glob("*.bicep"):
        shutil.copyfile(bicep, directory / bicep.name)
    main = directory / "main.bicep"
    cli(binary, "restore", main)
    result = directory / "main.json"
    cli(binary, "build", main, "--no-restore", "--outfile", result)
    return load(result)


def snapshot(binary, directory, values):
    inputs = directory / "inputs.json"
    inputs.write_text(json.dumps(values), encoding="utf-8")
    params = directory / "scenario.bicepparam"
    assignments = [f"param {k} = loadJsonContent('./inputs.json').{k}" for k in values]
    params.write_text("\n".join(["using './main.bicep'", *assignments, ""]), encoding="utf-8")
    cli(binary, "snapshot", params, "--mode", "overwrite", "--location", "eastus",
        "--resource-group", "rg-hub-test", "--deployment-name", "topology-test",
        "--subscription-id", "00000000-0000-0000-0000-000000000001")
    result = load(params.with_suffix(".snapshot.json"))
    assert not result["diagnostics"], result["diagnostics"]
    return result


def network_contract(snapshot_result):
    """The original declares subnets inline. AVM deploys them as child resources."""
    normalized = {}

    def subnet(name, props):
        normalized[(SUBNET, name)] = {k: props.get(k) for k in ("addressPrefix", "networkSecurityGroup", "routeTable")}

    for r in snapshot_result["predictedResources"]:
        kind, name = r["type"], r["name"]
        props = r.get("properties", {})
        if kind == SUBNET:
            subnet(name, props)
        elif kind == VNET:
            normalized[(kind, name)] = (props["addressSpace"]["addressPrefixes"], r["location"], r["tags"])
            for child in props.get("subnets", []):
                subnet(f"{name}/{child['name']}", child["properties"])
        else:
            normalized[(kind, name)] = {k: r.get(k) for k in ("properties", "location", "tags", "sku", "zones")}

    return normalized


def check_spoke_path(result, mode, spokes):
    resources = result["predictedResources"]
    source, target, isolated = spokes

    def kind(suffix):
        return [r for r in resources if r["type"].endswith("/" + suffix)]

    edges = {(
        r["id"].split("/virtualNetworks/")[-1].split("/")[0],
        r["properties"]["remoteVirtualNetwork"]["id"].split("/")[-1],
    ) for r in kind("virtualNetworkPeerings")}
    pair = {(source["vnetName"], target["vnetName"]), (target["vnetName"], source["vnetName"])}
    direct = {edge for edge in edges if all(name in {s["vnetName"] for s in spokes} for name in edge)}
    assert direct == (pair if mode == "direct" else set())
    if mode == "direct":
        assert all(not r["properties"]["allowForwardedTraffic"] for r in kind("virtualNetworkPeerings")
                   if "/direct-to-" in r["id"])
    firewall, = kind("azureFirewalls")
    tables = {r["name"]: r for r in kind("routeTables")}
    contract = network_contract(result)
    for spoke, remote in [(source, target), (target, source), (isolated, None)]:
        table = tables[spoke["vnetName"] + "-rt"]
        subnet = contract[(SUBNET, spoke["vnetName"] + "/" + spoke["subnetName"])]
        assert subnet["routeTable"]["id"] == table["id"]
        assert not table["properties"]["disableBgpRoutePropagation"]
        routes = [r["properties"] for r in table["properties"]["routes"]]
        destinations = {"0.0.0.0/0"}
        if mode == "firewall" and remote:
            destinations.add(remote["addressSpace"])
        assert {r["addressPrefix"] for r in routes} == destinations
        assert all(r["nextHopType"] == "VirtualAppliance" and firewall["id"] in r["nextHopIpAddress"] for r in routes)
    collections = firewall["properties"].get("networkRuleCollections", [])
    if mode == "firewall":
        collection, = collections
        assert collection["properties"]["action"]["type"] == "Allow"
        rule, = collection["properties"]["rules"]
        assert rule == {
            "name": "workload-https", "sourceAddresses": [source["subnetPrefix"]],
            "destinationAddresses": [target["subnetPrefix"]], "destinationPorts": ["443"], "protocols": ["TCP"],
        }
    else:
        assert not collections


def check_modules(original, avm):
    original_defaults = {k: v["defaultValue"] for k, v in original["parameters"].items()}
    avm_defaults = {k: v["defaultValue"] for k, v in avm["parameters"].items()}
    assert avm_defaults == dict(original_defaults, enableAvmTelemetry=False), "Input defaults differ"
    assert avm["outputs"].keys() == original["outputs"].keys(), "Output names differ"

    deployments = [r for r in avm["resources"] if r["type"] == "Microsoft.Resources/deployments"]
    networks = [r for r in deployments if "addressPrefixes" in r["properties"]["parameters"]]
    assert len(networks) == 2 and sum("copy" in r for r in networks) == 1, "Expected hub and spoke AVMs"
    for network in networks:
        params = network["properties"]["parameters"]
        assert params["enableTelemetry"]["value"] == "[parameters('enableAvmTelemetry')]", "AVM telemetry switch disconnected"
        assert "diagnosticSettings" not in params, "Bicep should omit workload diagnostics"
        template = network["properties"]["template"]
        resources = template["resources"].values() if isinstance(template["resources"], dict) else template["resources"]
        telemetry = [r for r in resources if r["type"] == "Microsoft.Resources/deployments"
                     and r.get("condition") == "[parameters('enableTelemetry')]"]
        assert len(telemetry) == 1 and "0.10.2" in telemetry[0]["name"], "Expected the pinned AVM telemetry deployment"

    pairs, = [r for r in deployments if r.get("copy", {}).get("name") == "peerings"]
    assert pairs["copy"]["batchSize"] == 1, "Peering pairs must serialize changes to the hub"
    for network in networks:
        assert any(network["name"][1:-1] in dep for dep in pairs["dependsOn"]), "Peering starts before its VNet is ready"
    peers = pairs["properties"]["template"]["resources"]
    reverse, = [r for r in peers if r["properties"]["useRemoteGateways"] == "[parameters('useHubGateway')]"]
    assert any("parameters('hubName')" in dep and "virtualNetworkPeerings" in dep for dep in reverse["dependsOn"]), "Spoke peering must wait for the hub direction"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep", help="Path to Bicep CLI 0.49.2")
    args = parser.parse_args()
    sample = {k: v["value"] for k, v in load(ORIGINAL / "parameters.example.json")["parameters"].items()}
    custom = dict(sample, enableFirewall=False, enableGatewayTransit=True, allowGatewayTransitToSpokes=True,
                  enableResourceLock=True, hubVnetName="hub-lab", tags={"Environment": "Test"},
                  spokes=[dict(name="ops", vnetName="spoke-ops", addressSpace="10.33.0.0/16",
                               subnetName="management", subnetPrefix="10.33.4.0/24", tags={"Owner": "Ops"})])
    with tempfile.TemporaryDirectory(prefix="hub-spoke-avm-") as tmp:
        base_dir, avm_dir = Path(tmp) / "original", Path(tmp) / "avm"
        base = compile_starter(args.bicep, ORIGINAL, base_dir)
        avm = compile_starter(args.bicep, VARIANT, avm_dir)
        check_modules(base, avm)
        spokes = sample["spokes"] + [dict(name="isolated", vnetName="spoke-isolated", addressSpace="10.63.0.0/16",
                                          subnetName="workload", subnetPrefix="10.63.1.0/24", tags={})]
        scenarios = [("defaults", {}, False), ("shipped sample", sample, False),
                     ("custom spoke, firewall off, telemetry on", custom, True)]
        for mode in ("direct", "firewall"):
            pair = dict(source=spokes[0]["name"], destination=spokes[1]["name"], mode=mode)
            scenarios.append((mode, dict(sample, spokes=spokes, spokeConnection=pair), False))
        for label, values, telemetry in scenarios:
            original_snapshot = snapshot(args.bicep, base_dir, values)
            avm_values = dict(values, enableAvmTelemetry=True) if telemetry else values
            avm_snapshot = snapshot(args.bicep, avm_dir, avm_values)
            expected, actual = network_contract(original_snapshot), network_contract(avm_snapshot)
            assert actual.keys() == expected.keys(), f"{label}: resource differences {actual.keys() ^ expected.keys()}"
            for key in expected:
                assert actual[key] == expected[key], f"{label}: {key} differs: {actual[key]} versus {expected[key]}"
            assert original_snapshot["outputs"] == avm_snapshot["outputs"], f"{label}: output values differ"
            if "spokeConnection" in values:
                check_spoke_path(original_snapshot, label, spokes)
                check_spoke_path(avm_snapshot, label, spokes)
            assert not any(k[0].lower() in {"microsoft.insights/diagnosticsettings", "microsoft.operationalinsights/workspaces"}
                           for k in actual), f"{label}: workload monitoring was enabled"
            print(f"{label}: {len(actual)} resources and all six outputs matched the original")


if __name__ == "__main__":
    main()
