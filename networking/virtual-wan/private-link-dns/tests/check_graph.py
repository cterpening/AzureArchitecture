"""Check the resources that implement each Virtual WAN DNS path in evaluated Azure templates."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
EXAMPLE = json.loads((ROOT / "topology.example.json").read_text())


def graph(binary, folder, topology, negative=False):
    params = folder / "case.bicepparam"
    params.write_text(
        "using './main.json'\n" + f"param topology = json('{json.dumps(topology)}')\n",
        encoding="utf-8",
    )
    p = subprocess.run(
        [
            binary,
            "snapshot",
            str(params),
            "--mode",
            "overwrite",
            "--subscription-id",
            "00000000-0000-0000-0000-000000000001",
            "--location",
            "eastus2",
            "--resource-group",
            "rg-private-dns",
        ],
        text=True,
        capture_output=True,
    )
    if negative:
        evidence = (
            p.stdout + p.stderr
            if p.returncode
            else params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
        )
        assert "Choose distinct regional accounts" in evidence, evidence[:800]
        return []
    assert p.returncode == 0, p.stderr
    doc = json.loads(
        params.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    assert not doc["diagnostics"], doc["diagnostics"]
    return doc["predictedResources"]


def verify(resources, topology):
    def by_type(t):
        return [r for r in resources if r["type"].lower() == t.lower()]

    def get(t, name):
        (match,) = [
            r for r in by_type(t) if r["name"].lower().split("/")[-1] == name.lower()
        ]
        return match

    network = "Microsoft.Network/"
    hubs = by_type(network + "virtualHubs")
    (zone,) = by_type(network + "privateDnsZones")
    assert zone["name"] == "privatelink.blob.core.windows.net" and len(hubs) == len(
        topology["regions"]
    )
    assert len(by_type("Microsoft.ManagedIdentity/userAssignedIdentities")) == 1
    grants = by_type("Microsoft.Authorization/roleAssignments")
    reads = by_type("Microsoft.Insights/diagnosticSettings")
    for spec in topology["regions"].values():
        account_id = get("Microsoft.Storage/storageAccounts", spec["storageAccount"])[
            "id"
        ]
        (reader,) = [r for r in grants if r["id"].startswith(account_id + "/")]
        assert (
            reader["properties"]["roleDefinitionId"]
            .lower()
            .endswith("/2a2b9908-6ea1-4ae2-8e65-a410df84e7d1")
        )
        (read,) = [
            r
            for r in reads
            if r["id"].startswith(account_id + "/blobServices/default/")
        ]
        assert read["properties"]["logs"] == [
            {"category": "StorageRead", "enabled": True}
        ]
    for key, spec in topology["regions"].items():
        prefix = "vwan-private-dns-" + key
        hub = get(network + "virtualHubs", prefix + "-hub")
        assert hub["location"] == spec["location"]
        vnets = {
            name: get(network + "virtualNetworks", prefix + "-" + name)
            for name in ("extension", "workload", "operations")
        }
        connections = [
            r
            for r in by_type(network + "virtualHubs/hubVirtualNetworkConnections")
            if r["id"].lower().startswith(hub["id"].lower() + "/")
        ]
        assert {r["properties"]["remoteVirtualNetwork"]["id"] for r in connections} == {
            r["id"] for r in vnets.values()
        }
        resolver = get(network + "dnsResolvers", prefix + "-resolver")
        assert (
            resolver["properties"]["virtualNetwork"]["id"] == vnets["extension"]["id"]
        )
        plugs = by_type(network + "dnsResolvers/inboundEndpoints")
        (inbound,) = [
            r for r in plugs if r["id"].lower().startswith(resolver["id"].lower() + "/")
        ]
        (ip,) = inbound["properties"]["ipConfigurations"]
        assert ip["privateIpAddress"] == spec["inboundIp"] and ip["subnet"][
            "id"
        ].endswith("-extension/subnets/inbound")
        forwards = get(network + "dnsForwardingRulesets", prefix + "-rules")
        assert forwards["properties"]["dnsResolverOutboundEndpoints"][0]["id"].endswith(
            "-resolver/outboundEndpoints/outbound"
        )
        (rule,) = [
            r
            for r in by_type(network + "dnsForwardingRulesets/forwardingRules")
            if r["id"].startswith(forwards["id"] + "/")
        ]
        assert rule["properties"]["domainName"] == topology["branchDomain"]
        assert {r["ipAddress"] for r in rule["properties"]["targetDnsServers"]} == set(
            topology["branchDns"]
        )
        link = get(
            network + "privateDnsZones/virtualNetworkLinks", prefix + "-extension"
        )
        assert (
            link["id"].startswith(zone["id"] + "/")
            and link["properties"]["virtualNetwork"]["id"] == vnets["extension"]["id"]
        )
        policy = get(network + "firewallPolicies", prefix + "-policy")
        assert policy["properties"]["dnsSettings"] == {
            "enableProxy": True,
            "servers": [spec["inboundIp"]],
        }
        firewall = get(network + "azureFirewalls", prefix + "-fw")
        assert (
            firewall["properties"]["firewallPolicy"]["id"] == policy["id"]
            and firewall["properties"]["virtualHub"]["id"] == hub["id"]
        )
        # A secured hub allocates its private firewall VIP at runtime. Bicep snapshot keeps that reference symbolic.
        work_dns = vnets["workload"]["properties"]["dhcpOptions"]["dnsServers"]
        ops_dns = vnets["operations"]["properties"]["dhcpOptions"]["dnsServers"]
        assert len(work_dns) == 1 and work_dns == ops_dns and work_dns[0], work_dns
        (intent,) = [
            r
            for r in by_type(network + "virtualHubs/routingIntent")
            if r["id"].startswith(hub["id"] + "/")
        ]
        assert intent["properties"]["routingPolicies"][0]["nextHop"] == firewall["id"]
        (collections,) = [
            r
            for r in by_type(network + "firewallPolicies/ruleCollectionGroups")
            if r["id"].startswith(policy["id"] + "/")
        ]
        rules = {
            r["name"]: r
            for r in collections["properties"]["ruleCollections"][0]["rules"]
        }
        assert set(rules["private-blob"]["destinationFqdns"]) == {
            v["storageAccount"] + ".blob.core.windows.net"
            for v in topology["regions"].values()
        }
        assert set(rules["to-resolver"]["destinationAddresses"]) == {
            v["inboundIp"] for v in topology["regions"].values()
        }
        account = get("Microsoft.Storage/storageAccounts", spec["storageAccount"])
        assert account["properties"]["publicNetworkAccess"] == "Disabled"
        endpoint = get(network + "privateEndpoints", prefix + "-blob")
        assert (
            endpoint["properties"]["ipConfigurations"][0]["properties"][
                "privateIPAddress"
            ]
            == spec["endpointIp"]
        )
        assert (
            endpoint["properties"]["privateLinkServiceConnections"][0]["properties"][
                "privateLinkServiceId"
            ]
            == account["id"]
        )
        (pg,) = [
            r
            for r in by_type(network + "privateEndpoints/privateDnsZoneGroups")
            if r["id"].startswith(endpoint["id"] + "/")
        ]
        assert (
            pg["properties"]["privateDnsZoneConfigs"][0]["properties"][
                "privateDnsZoneId"
            ]
            == zone["id"]
        )
        assert len(by_type(network + "privateDnsZones/virtualNetworkLinks")) == len(
            topology["regions"]
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    binary = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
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
        single = dict(EXAMPLE, regions={"east": EXAMPLE["regions"]["east"]})
        verify(graph(binary, folder, single), single)
        verify(graph(binary, folder, EXAMPLE), EXAMPLE)
        for suffix in (
            "blob.core.windows.net.",
            "CORP.blob.core.windows.net.",
            "core.windows.net.",
        ):
            graph(binary, folder, dict(EXAMPLE, branchDomain=suffix), True)
        unrelated = dict(single, branchDomain="otherblob.core.windows.net.")
        verify(graph(binary, folder, unrelated), unrelated)
    print(
        "Regional hub extension, single-region workload and two-region DNS graphs passed."
    )


if __name__ == "__main__":
    main()
