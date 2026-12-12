"""Exercise both preparation entry points and snapshot the actual Bicep resource graph for every site."""
import argparse
import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import landscape

KEY = ROOT.parents[2] / "scripts/fixtures/terraform-test.pub"


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def snapshot(cli, directory, template, parameters, subscription, reject=False):
    directory.mkdir(exist_ok=True)
    inputs = directory / "inputs.json"
    inputs.write_text(json.dumps(parameters), encoding="utf-8")
    source = directory / "case.bicepparam"
    relative = Path(os.path.relpath(template, directory)).as_posix()
    source.write_text("using '" + relative + "'\n" +
                      "".join(f"param {k} = loadJsonContent('./inputs.json').{k}\n" for k in parameters), encoding="utf-8")
    run = subprocess.run([cli, "snapshot", str(source), "--mode", "overwrite", "--subscription-id", subscription,
                          "--tenant-id", "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "--location", "eastus2",
                          "--deployment-name", "sap-landscape-test"], text=True, capture_output=True)
    if reject:
        assert run.returncode and "Check the subscription scopes" in run.stderr + run.stdout, run.stderr + run.stdout
        return
    assert run.returncode == 0, run.stderr + run.stdout
    result = read(source.with_suffix(".snapshot.json"))
    assert not result["diagnostics"], result["diagnostics"]
    return result["predictedResources"]


def resources(graph, kind):
    return [r for r in graph if r["type"].lower() == kind.lower()]


def check_topology(cli, work):
    example = ROOT / "example.json"
    config = read(example)
    sites = landscape.make_sites(config, KEY.read_text().strip())
    templates = {}
    for role, path in {"sites": ROOT.parent / "bicep/main.bicep", "fabric": ROOT / "bicep/main.bicep"}.items():
        templates[role] = work / (role + ".json")
        subprocess.run([cli, "build", str(path), "--outfile", str(templates[role])], check=True)
    def prepare(engine, phase, ok=True):
        run = subprocess.run([sys.executable, str(ROOT / "landscape.py"), "prepare", phase, "--engine", engine,
                              "--config", str(example), "--ssh-key", str(KEY), "--directory", str(work / engine)],
                             capture_output=True, text=True)
        assert (run.returncode == 0) == ok, run.stderr
    for engine in ("terraform", "bicep"):
        prepare(engine, "sites")
        prepare(engine, "fabric", False)

    outputs = {}
    all_names = set()
    for tier, spec in sites.items():
        native = read(work / "terraform" / tier / "sites/landscape.auto.tfvars.json")
        params = {k: v["value"] for k, v in read(work / "bicep" / tier / "sites/parameters.json")["parameters"].items()}
        assert {landscape.camel(k): v for k, v in native.items()} == params
        graph = snapshot(cli, work / "snap", templates["sites"], params, spec["subscription"])
        machines = resources(graph, "Microsoft.Compute/virtualMachines")
        assert len(machines) == (6 if tier in ("production", "recovery", "preproduction") else 3)
        hosts = [r["properties"]["osProfile"]["computerName"] for r in machines]
        assert not (set(hosts) & all_names) and all(len(n) <= 13 for n in hosts)
        all_names.update(hosts)
        assert all(vm["identity"]["type"] == "SystemAssigned" for vm in machines)
        vnet, = resources(graph, "Microsoft.Network/virtualNetworks")
        workspace, = resources(graph, "Microsoft.OperationalInsights/workspaces")
        outputs[tier] = {"vnet": vnet["id"], "workspace": workspace["id"]}
        app, db = [next(n for n in resources(graph, "Microsoft.Network/networkSecurityGroups") if n["name"].startswith("nsg-" + tier_name))
                   for tier_name in ("app", "db")]
        def rules(nsg):
            return {r["name"]: r["properties"] for r in nsg["properties"]["securityRules"]}
        assert rules(db)["landscape-hana-probe"]["sourceAddressPrefix"] == "AzureLoadBalancer"
        assert rules(app)["landscape-ascs-probe"]["destinationPortRanges"] == ["62100"]
        assert rules(db)["landscape-hana-from-app"]["sourceAddressPrefix"] == native["subnet_app_prefix"]
        if tier in ("production", "recovery"):
            remote = sites["production" if tier == "recovery" else "recovery"]["params"]["subnet_db_prefix"]
            assert rules(db)["landscape-hana-dr"]["sourceAddressPrefix"] == remote
            assert rules(db)["landscape-hana-dr"]["destinationPortRanges"] == ["40000-40099"]
        else:
            assert "landscape-hana-dr" not in rules(db)
    for engine in ("bicep", "terraform"):
        landscape.save(work / engine / "site-outputs.json", outputs)
        prepare(engine, "fabric")

    for tier, spec in sites.items():
        params = read(work / "terraform" / tier / "fabric/landscape.auto.tfvars.json")
        assert params == {k: v["value"] for k, v in read(work / "bicep" / tier / "fabric/parameters.json")["parameters"].items()}
        graph = snapshot(cli, work / "snap", templates["fabric"], params, spec["subscription"])
        links = resources(graph, "Microsoft.Network/virtualNetworks/virtualNetworkPeerings")
        hub = next(l for l in links if l["properties"]["allowGatewayTransit"])
        spoke = next(l for l in links if l["properties"]["useRemoteGateways"])
        assert hub["id"].lower().startswith(spec["hub"].lower() + "/") and hub["properties"]["remoteVirtualNetwork"]["id"] == outputs[tier]["vnet"]
        assert spoke["id"].lower().startswith(outputs[tier]["vnet"].lower() + "/") and spoke["properties"]["remoteVirtualNetwork"]["id"] == spec["hub"]
        assert len(links) == (3 if tier in ("production", "recovery") else 2)
        if tier in ("production", "recovery"):
            partner, = [link for link in links if link["id"].endswith("/to-sap-database-partner")]
            assert partner["properties"]["remoteVirtualNetwork"]["id"] == outputs["production" if tier == "recovery" else "recovery"]["vnet"]
            assert not any(partner["properties"][flag] for flag in ("allowGatewayTransit", "allowForwardedTraffic", "useRemoteGateways"))
        vol, = resources(graph, "Microsoft.NetApp/netAppAccounts/capacityPools/volumes")
        account, = resources(graph, "Microsoft.NetApp/netAppAccounts")
        diag, = resources(graph, "Microsoft.Insights/diagnosticSettings")
        props = vol["properties"]
        assert account["identity"]["type"] == "SystemAssigned" and diag["properties"]["workspaceId"] == outputs[tier]["workspace"]
        assert props["protocolTypes"] == ["NFSv4.1"] and props["subnetId"] == outputs[tier]["vnet"] + "/subnets/snet-anf"
        rule, = props["exportPolicy"]["rules"]
        assert rule["allowedClients"] == spec["params"]["subnet_app_prefix"] and rule["nfsv41"] and rule["unixReadWrite"]
        if tier == "production":
            primary_volume = vol["id"]
        if tier == "recovery":
            replica = props["dataProtection"]["replication"]
            assert props["volumeType"] == "DataProtection" and replica["remoteVolumeResourceId"].lower() == primary_volume.lower()
            assert replica["replicationSchedule"] == "_10minutely"
        else:
            assert "dataProtection" not in props
    rejected = landscape.fabric_params(sites, "recovery", outputs)
    del rejected["site"]["replication_source"]
    snapshot(cli, work / "snap", templates["fabric"], rejected, sites["recovery"]["subscription"], True)
    for path, bad in [
        (("production_subscription",), config["nonproduction_subscription"]),
        (("recovery_region",), config["primary_region"]),
        (("hubs", "recovery", "cidr"), config["landscape_cidr"]),
    ]:
        invalid = copy.deepcopy(config)
        target = invalid
        for key in path[:-1]:
            target = target[key]
        target[path[-1]] = bad
        try:
            landscape.make_sites(invalid, KEY.read_text().strip())
        except ValueError:
            continue
        raise AssertionError(f"accepted invalid {path}")
    print("Verified six deployments, complete native/Bicep input parity, twelve gateway-transit peerings, two direct database peerings and one protected NFS destination.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as work:
        check_topology(args.bicep, Path(work))
