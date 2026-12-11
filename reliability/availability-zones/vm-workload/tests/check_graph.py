"""Evaluate resource wiring in both deployment profiles, including scoped policy and TLS boundaries."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROFILE = json.loads((ROOT / "profile.example.json").read_text())
PLATFORM = json.loads((ROOT / "platform.example.json").read_text())


def snapshot(cli, folder, profile, platform=None, reject=False):
    path = folder / "profile.bicepparam"
    content = (
        "using './main.json'\nparam profile = json('" + json.dumps(profile) + "')\n"
    )
    if platform:
        content += "param platform = json('" + json.dumps(platform) + "')\n"
    path.write_text(content, encoding="utf-8")
    call = subprocess.run(
        [
            cli,
            "snapshot",
            str(path),
            "--mode",
            "overwrite",
            "--subscription-id",
            PROFILE["workloadSubscription"],
            "--location",
            PROFILE["location"],
            "--resource-group",
            "rg-tierdemo",
        ],
        capture_output=True,
        text=True,
    )
    if call.returncode:
        assert (
            reject and "Invalid workload subscription" in call.stdout + call.stderr
        ), (call.stdout + call.stderr)
        return
    value = json.loads(
        path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig")
    )
    if reject:
        assert "Invalid workload subscription" in json.dumps(value), value[
            "diagnostics"
        ]
        return
    assert not value["diagnostics"], value["diagnostics"]
    return value["predictedResources"]


def check(resources, platform):
    def all_of(kind):
        return [r for r in resources if r["type"].lower() == kind.lower()]

    def one(kind):
        (match,) = all_of(kind)
        return match

    n = "Microsoft.Network/"
    vnet = one(n + "virtualNetworks")
    subs = {s["name"]: s["properties"] for s in vnet["properties"]["subnets"]}
    assert set(subs) == {"ingress", "front", "api"}
    groups = {
        r["name"]: r["properties"]["securityRules"]
        for r in all_of(n + "networkSecurityGroups")
    }
    for name, src in {
        "ingress": PROFILE["network"]["clientPrefix"],
        "front": PROFILE["network"]["ingress"],
        "api": PROFILE["network"]["front"],
    }.items():
        assert subs[name]["networkSecurityGroup"]["id"].endswith("-" + name + "-nsg")
        assert (
            groups["tierdemo-" + name + "-nsg"][0]["properties"]["sourceAddressPrefix"]
            == src
        )
    gateway = one(n + "applicationGateways")["properties"]
    (listener,) = gateway["httpListeners"]
    assert listener["properties"]["protocol"] == "Https" and listener["properties"][
        "frontendIPConfiguration"
    ]["id"].endswith("/private")
    assert (
        gateway["backendHttpSettingsCollection"][0]["properties"]["hostName"]
        == PROFILE["frontHost"]
    )
    assert (
        gateway["sslCertificates"][0]["properties"]["keyVaultSecretId"]
        == PROFILE["gatewaySecretUri"]
    )
    assert (
        one(n + "ApplicationGatewayWebApplicationFirewallPolicies")["properties"][
            "policySettings"
        ]["mode"]
        == "Prevention"
    )
    load = one(n + "loadBalancers")["properties"]
    assert (
        load["frontendIPConfigurations"][0]["properties"]["privateIPAddress"]
        == PROFILE["network"]["backendIp"]
    )
    assert load["probes"][0]["properties"]["protocol"] == "Https"
    scales = all_of("Microsoft.Compute/virtualMachineScaleSets")
    assert len(scales) == 2
    for scale in scales:
        name = scale["name"].rsplit("-", 1)[1]
        assert scale["zones"] == PROFILE["zones"] and scale["sku"]["capacity"] == len(
            PROFILE["zones"]
        )
        assert (
            scale["properties"]["orchestrationMode"] == "Flexible"
            and scale["properties"]["zoneBalance"]
        )
        machine = scale["properties"]["virtualMachineProfile"]
        storage = machine["storageProfile"]
        assert storage["imageReference"]["id"] == PROFILE[name + "Image"]
        assert storage["dataDisks"][0]["managedDisk"]["storageAccountType"] == (
            "Premium_ZRS" if name == "api" else "Premium_LRS"
        )
        nic = machine["networkProfile"]["networkInterfaceConfigurations"][0][
            "properties"
        ]["ipConfigurations"][0]["properties"]
        assert (
            nic["subnet"]["id"].endswith("/subnets/" + name)
            and "publicIPAddressConfiguration" not in nic
        )
        binding = (
            "loadBalancerBackendAddressPools"
            if name == "api"
            else "applicationGatewayBackendAddressPools"
        )
        assert nic[binding][0]["id"].endswith("/backendAddressPools/" + name)
    assert len(all_of("Microsoft.ManagedIdentity/userAssignedIdentities")) == 3
    grants = all_of("Microsoft.Authorization/roleAssignments")
    assert len(grants) == 3 and all(
        grant["properties"]["roleDefinitionId"]
        .lower()
        .endswith("/4633458b-17de-408a-b874-0445c86b69e6")
        for grant in grants
    )
    diag = one("Microsoft.Insights/diagnosticSettings")["properties"]
    assert {log["category"] for log in diag["logs"]} == {
        "ApplicationGatewayAccessLog",
        "ApplicationGatewayFirewallLog",
    }
    if platform:
        assert not all_of(n + "natGateways") and not all_of(
            "Microsoft.OperationalInsights/workspaces"
        )
        peer = one(n + "virtualNetworks/virtualNetworkPeerings")["properties"]
        route = one(n + "routeTables")
        assert (
            peer["remoteVirtualNetwork"]["id"] == platform["hubId"]
            and peer["allowForwardedTraffic"]
        )
        assert (
            route["properties"]["routes"][0]["properties"]["nextHopIpAddress"]
            == platform["firewallIp"]
        )
        assert all(
            subs[name]["routeTable"]["id"] == route["id"] for name in ("front", "api")
        )
        assert (
            vnet["properties"]["dhcpOptions"]["dnsServers"] == platform["dnsServers"]
            and diag["workspaceId"] == platform["sharedWorkspaceId"]
        )
    else:
        nat = one(n + "natGateways")
        assert all(
            subs[name]["natGateway"]["id"] == nat["id"] for name in ("front", "api")
        )
        assert (
            not all_of(n + "routeTables")
            and diag["workspaceId"]
            == one("Microsoft.OperationalInsights/workspaces")["id"]
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    cli = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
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
        check(snapshot(cli, folder, PROFILE), None)
        check(snapshot(cli, folder, PROFILE, PLATFORM), PLATFORM)
        snapshot(
            cli,
            folder,
            dict(PROFILE, workloadSubscription="00000000-0000-0000-0000-000000000099"),
            PLATFORM,
            reject=True,
        )
        snapshot(cli, folder, dict(PROFILE, zones=["1", "1"]), reject=True)
        snapshot(cli, folder, dict(PROFILE, frontImage="latest"), reject=True)
    print(
        "Standalone and landing-zone VM graphs, workload scope and distinct zone checks passed."
    )
