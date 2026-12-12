"""Render both engines' inputs and evaluate the hub, workload and production SAP resource graphs."""

import argparse
import copy
import json
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from prepare import prepare


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def evaluate(cli, work, template, params, sub, rg=None, rejected=False):
    work.mkdir(exist_ok=True)
    inputs = work / "inputs.json"
    inputs.write_text(json.dumps(params), encoding="utf-8")
    source = work / "case.bicepparam"
    source.write_text(
        f"using '../{template}.json'\n"
        + "".join(
            f"param {k} = loadJsonContent('./inputs.json').{k}\n" for k in params
        ),
        encoding="utf-8",
    )
    cmd = [
        cli,
        "snapshot",
        str(source),
        "--mode",
        "overwrite",
        "--subscription-id",
        sub,
        "--location",
        "eastus2",
        "--deployment-name",
        "sap-edge",
    ]
    if rg:
        cmd += ["--resource-group", rg]
    result = subprocess.run(cmd, text=True, capture_output=True)
    if rejected:
        assert result.returncode != 0 and "Supply" in result.stderr + result.stdout, (
            result.stderr + result.stdout
        )
        return
    assert result.returncode == 0, result.stderr + result.stdout
    result = read(source.with_suffix(".snapshot.json"))
    assert not result["diagnostics"], result["diagnostics"]
    return result["predictedResources"]


def by_type(graph, kind):
    return [r for r in graph if r["type"].lower() == kind.lower()]


def check(cli, work):
    conf = read(ROOT / "example.json")
    fixture = read(ROOT / "terraform/tests/audit.tfvars.json")
    pub = ROOT.parents[2] / "scripts/fixtures/terraform-test.pub"
    import base64

    cert = work / "test.pem"
    cert.write_text(
        ssl.DER_cert_to_PEM_cert(base64.b64decode(fixture["backend_ca_der_base64"]))
    )
    out = work / "prepared"
    subprocess.run(
        [
            sys.executable,
            str(ROOT / "prepare.py"),
            "--config",
            str(ROOT / "example.json"),
            "--directory",
            str(out),
            "--ssh-key",
            str(pub),
            "--backend-ca",
            str(cert),
        ],
        check=True,
    )
    values = {
        role: {
            k: v["value"]
            for k, v in read(out / (role + ".parameters.json"))["parameters"].items()
        }
        for role in ("hub", "production", "workload")
    }
    for role in values:
        original = read(out / (role + ".tfvars.json"))
        converted = {
            {
                "backend_ca_der_base64": "backendCaDerBase64",
                "internet_edge": "internetEdge",
                "ssh_public_key": "sshPublicKey",
            }.get(k, k): v
            for k, v in original.items()
        }
        assert converted == values[role]
    for role, template in {
        "hub": ROOT / "bicep/main.bicep",
        "workload": ROOT / "workload-side/bicep/main.bicep",
        "production": ROOT.parent / "bicep/main.bicep",
    }.items():
        subprocess.run(
            [cli, "build", str(template), "--outfile", str(work / (role + ".json"))],
            check=True,
        )
    hubsub = conf["hub_vnet_id"].split("/")[2]
    workloadsub = conf["workload_resource_group_id"].split("/")[2]
    hub = evaluate(
        cli,
        work / "eval",
        "hub",
        values["hub"],
        hubsub,
        values["hub"]["edge"]["hub_resource_group"],
    )
    spoke = evaluate(
        cli,
        work / "eval",
        "workload",
        values["workload"],
        workloadsub,
        values["workload"]["site"]["resource_group"],
    )
    sap = evaluate(
        cli,
        work / "eval",
        "production",
        dict(
            values["production"],
            projectName="sapprd",
            environment="prod",
            sapSid="PRD",
            adminSshPublicKey=pub.read_text().strip(),
            subnetAppPrefix=conf["production_cidr"],
        ),
        workloadsub,
    )
    (gateway,) = by_type(hub, "Microsoft.Network/applicationGateways")
    props = gateway["properties"]
    (listener,) = props["httpListeners"]
    (backend,) = props["backendHttpSettingsCollection"]
    assert (
        listener["properties"]["protocol"]
        == backend["properties"]["protocol"]
        == "Https"
    )
    assert (
        listener["properties"]["hostName"]
        == backend["properties"]["hostName"]
        == conf["hostname"]
    )
    assert (
        backend["properties"]["trustedRootCertificates"]
        and props["sslCertificates"][0]["properties"]["keyVaultSecretId"]
        == conf["secret_uri"]
    )
    assert {
        v["ipAddress"]
        for v in props["backendAddressPools"][0]["properties"]["backendAddresses"]
    } == set(conf["dispatcher_ips"])
    assert props["probes"][0]["properties"]["path"] == "/sap/public/ping" and props[
        "probes"
    ][0]["properties"]["match"]["statusCodes"] == ["200-299"]
    (waf,) = by_type(
        hub, "Microsoft.Network/ApplicationGatewayWebApplicationFirewallPolicies"
    )
    (rule,) = waf["properties"]["customRules"]
    assert (
        waf["properties"]["policySettings"]["mode"] == "Prevention"
        and rule["action"] == "Block"
        and rule["matchConditions"][0]["matchValues"] == ["/sap/wdisp/admin"]
    )
    (permissions,) = by_type(hub, "Microsoft.Authorization/roleAssignments")
    assert permissions["id"].lower().startswith(
        "[extensionresourceid('" + conf["secret_resource_id"].lower() + "',"
    ) and permissions["properties"]["roleDefinitionId"].endswith(
        "/4633458b-17de-408a-b874-0445c86b69e6"
    )
    (policy,) = by_type(hub, "Microsoft.Network/firewallPolicies/ruleCollectionGroups")
    nat, private, btp = policy["properties"]["ruleCollections"]
    n = nat["rules"][0]
    assert (
        n["sourceAddresses"] == conf["vendor_networks"]
        and n["destinationAddresses"] == [conf["firewall_public_ip"]]
        and n["translatedAddress"] == conf["router_ip"]
        and n["translatedPort"] == "3299"
    )
    expected = [
        ([conf["router_ip"]], conf["vendor_networks"], ["3299"]),
        ([conf["router_ip"]], conf["sap_app_ips"], ["3200"]),
        ([conf["connector_ip"]], conf["sap_app_ips"], ["44300"]),
    ]
    assert [
        (r["sourceAddresses"], r["destinationAddresses"], r["destinationPorts"])
        for r in private["rules"]
    ] == expected
    (tunnel,) = btp["rules"]
    assert (
        tunnel["sourceAddresses"] == [conf["connector_ip"]]
        and tunnel["targetFqdns"] == conf["btp_hosts"]
        and tunnel["protocols"] == [{"protocolType": "Https", "port": 443}]
    )
    (vnet,) = by_type(spoke, "Microsoft.Network/virtualNetworks")
    assert vnet["id"].lower() == values["hub"]["edge"]["perimeter_vnet_id"].lower()
    (subnet,) = vnet["properties"]["subnets"]
    assert (
        not subnet["properties"]["defaultOutboundAccess"]
        and subnet["properties"]["networkSecurityGroup"]
    )
    (routes,) = by_type(spoke, "Microsoft.Network/routeTables")
    assert {
        (r["properties"]["addressPrefix"], r["properties"]["nextHopIpAddress"])
        for r in routes["properties"]["routes"]
    } == {
        (p, conf["firewall_private_ip"]) for p in ("0.0.0.0/0", conf["production_cidr"])
    }
    vms = by_type(spoke, "Microsoft.Compute/virtualMachines")
    assert len(vms) == 4 and all(v["identity"]["type"] == "SystemAssigned" for v in vms)
    nics = by_type(spoke, "Microsoft.Network/networkInterfaces")
    private_ips = {
        n["properties"]["ipConfigurations"][0]["properties"]["privateIPAddress"]: n
        for n in nics
    }
    assert set(private_ips) == set(
        conf["dispatcher_ips"] + [conf["router_ip"], conf["connector_ip"]]
    )
    assert not any(
        "publicIPAddress" in n["properties"]["ipConfigurations"][0]["properties"]
        for n in nics
    )
    appnsg = next(
        r
        for r in by_type(sap, "Microsoft.Network/networkSecurityGroups")
        if r["name"].startswith("nsg-app")
    )
    acl = {r["name"]: r["properties"] for r in appnsg["properties"]["securityRules"]}
    assert (
        acl["web-dispatcher-tls"]["sourceAddressPrefix"] == conf["waf_cidr"]
        and acl["web-dispatcher-tls"]["destinationAddressPrefixes"]
        == conf["dispatcher_ips"]
    )
    assert (
        acl["connector-to-application"]["destinationPortRange"] == "44300"
        and acl["support-to-application"]["destinationPortRange"] == "3200"
    )
    (route,) = by_type(sap, "Microsoft.Network/routeTables")
    assert route["properties"]["routes"][0]["properties"] == {
        "addressPrefix": conf["perimeter_cidr"],
        "nextHopType": "VirtualAppliance",
        "nextHopIpAddress": conf["firewall_private_ip"],
    }
    rejected = copy.deepcopy(values["hub"])
    rejected["edge"]["btp_hosts"] = ["*.example.com"]
    evaluate(
        cli,
        work / "eval",
        "hub",
        rejected,
        hubsub,
        values["hub"]["edge"]["hub_resource_group"],
        True,
    )
    for key, bad in (
        ("vendor_networks", ["0.0.0.0/0"]),
        ("waf_cidr", conf["perimeter_cidr"]),
        ("connector_ip", conf["router_ip"]),
    ):
        try:
            prepare(conf | {key: bad}, pub.read_text().strip(), cert.read_text())
        except ValueError:
            continue
        raise AssertionError(f"invalid input accepted for {key}")
    print(
        "Verified separate hub/workload subscriptions, private SAP roles, scoped rules and return routes, two trusted TLS hops, WAF prevention, secret-only access and denied wildcard/public input."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as path:
        check(args.bicep, Path(path))
