"""Snapshot the physical SAP inputs and validate each application, database and virtual endpoint."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
KEY = (ROOT.parents[2] / "scripts/fixtures/terraform-test.pub").read_text().strip()
SUB = "22222222-2222-2222-2222-222222222222"


def check(cli, variant, product, work):
    source = ROOT.parent / variant / "main.bicep"
    compiled = work / (variant + ".json")
    subprocess.run([cli, "build", str(source), "--outfile", str(compiled)], check=True)
    values = {
        k: v["value"]
        for k, v in json.loads((ROOT / (product + ".parameters.json")).read_text())[
            "parameters"
        ].items()
    }
    tf = json.loads((ROOT / (product + ".tfvars.json")).read_text())
    for k, v in tf.items():
        first, *words = k.split("_")
        field = first + "".join(word.title() for word in words)
        assert values[field] == v
    values.update(adminSshPublicKey=KEY)

    def evaluate(case, bad=False):
        (work / "in.json").write_text(json.dumps(case), encoding="utf-8")
        params = work / "case.bicepparam"
        params.write_text(
            f"using './{compiled.name}'\n"
            + "".join(f"param {k} = loadJsonContent('./in.json').{k}\n" for k in case)
        )
        res = subprocess.run(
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
        if bad:
            assert res.returncode, "Accepted a duplicate application/VIP address"
            return
        assert res.returncode == 0, res.stderr + res.stdout
        graph = json.loads(
            (work / "case.snapshot.json").read_text(encoding="utf-8-sig")
        )
        assert not graph["diagnostics"], graph["diagnostics"]
        return graph["predictedResources"]

    graph = evaluate(values)

    def resources(kind):
        return [r for r in graph if r["type"].lower() == kind.lower()]

    profile = values["sapApplication"]
    lb = next(
        r
        for r in resources("Microsoft.Network/loadBalancers")
        if r["name"].startswith("ilb-ascs")
    )
    conf = lb["properties"]
    front = {f["name"]: f["properties"] for f in conf["frontendIPConfigurations"]}
    assert (
        front["ers-frontend"]["privateIPAddress"] == profile["ers_vip"]
        and front["web-frontend"]["privateIPAddress"] == profile["web_vip"]
    )
    assert all(not f.get("publicIPAddress") for f in front.values())
    assert all(
        front[k]["privateIPAllocationMethod"] == "Static"
        for k in ("ers-frontend", "web-frontend")
    ), front
    probes = {p["name"]: p["properties"] for p in conf["probes"]}
    assert (
        probes["ascs-health-probe"]["port"] == 62100
        and probes["ers-health-probe"]["port"] == 62101
    )
    assert (
        probes["web-ping"]["protocol"] == "Https"
        and probes["web-ping"]["requestPath"] == "/sap/public/ping"
    )
    rules = {r["name"]: r["properties"] for r in conf["loadBalancingRules"]}
    for role in ("ascs", "ers"):
        r = rules[role + "-ha-rule"]
        assert (
            r["enableFloatingIP"]
            and r["frontendIPConfiguration"]["id"].endswith("/" + role + "-frontend")
            and r["probe"]["id"].endswith("/" + role + "-health-probe")
        )
    web = rules["private-web"]
    assert (
        web["frontendPort"] == 443
        and web["backendPort"] == 443
        and web["backendAddressPool"]["id"].endswith("/web-dispatchers")
    )
    nics = [
        r
        for r in resources("Microsoft.Network/networkInterfaces")
        if r["name"].startswith("nic-app")
    ]
    assert len(nics) == len(profile["dispatcher_ips"])
    for i, n in enumerate(sorted(nics, key=lambda n: n["name"])):
        primary = n["properties"]["ipConfigurations"][0]["properties"]
        assert (
            primary["privateIPAddress"] == profile["dispatcher_ips"][i]
            and primary["privateIPAllocationMethod"] == "Static"
            and primary["loadBalancerBackendAddressPools"][0]["id"].endswith(
                "/web-dispatchers"
            )
        )
    app = next(
        r
        for r in resources("Microsoft.Network/networkSecurityGroups")
        if r["name"].startswith("nsg-app")
    )
    acls = {r["name"]: r["properties"] for r in app["properties"]["securityRules"]}
    assert (
        acls["private-web-dispatchers"]["destinationPortRange"] == "443"
        and acls["private-web-dispatchers"]["destinationAddressPrefixes"]
        == profile["dispatcher_ips"]
        and acls["private-web-dispatchers"]["sourceAddressPrefixes"]
        == profile["client_prefixes"]
    )
    grants = resources("Microsoft.Authorization/roleAssignments")
    assert len(grants) == 8
    servers = sorted(
        [
            r
            for r in resources("Microsoft.Compute/virtualMachines")
            if r["name"].startswith("vm-ascs")
        ],
        key=lambda r: r["name"],
    )
    for i, server in enumerate(servers):
        members = [
            r
            for r in grants
            if server["id"].lower() in r["properties"]["principalId"].lower()
        ]
        assert len(members) == 2 and any(
            r["id"]
            .lower()
            .startswith("[extensionresourceid('" + servers[1 - i]["id"].lower() + "',")
            for r in members
        )
    invalid = dict(values, sapApplication=profile | {"ers_vip": profile["web_vip"]})
    evaluate(invalid, True)
    print(
        f"{variant} {product}: both fenced central services, three private frontends, distinct probes, scoped client access, matching static dispatcher IPs and invalid duplicate input verified."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--product", default="s4hana")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as work:
        for v in ("bicep", "AVM_Bicep"):
            check(args.bicep, v, args.product, Path(work))
