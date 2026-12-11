"""Check both Bicep profiles and trace example requests through their declared policies."""
import argparse
import base64
import ipaddress
import json
from pathlib import Path
import subprocess
import tempfile


STARTER = Path(__file__).resolve().parents[1]


def verify(resources):
    def resource(suffix):
        result, = [item for item in resources if item["type"].lower().endswith("/" + suffix.lower())]
        return result

    gateway = resource("applicationGateways")["properties"]
    waf = resource("applicationGatewayWebApplicationFirewallPolicies")
    assert gateway["firewallPolicy"]["id"] == waf["id"]
    assert waf["properties"]["policySettings"]["mode"] == "Prevention"
    blocked, = waf["properties"]["customRules"]
    condition, = blocked["matchConditions"]
    assert blocked["action"] == "Block" and condition["operator"] == "BeginsWith"
    assert condition["matchVariables"] == [{"variableName": "RequestUri"}]
    blocked_path, = condition["matchValues"]

    backend, = gateway["backendAddressPools"][0]["properties"]["backendAddresses"]
    backend_ip = backend["ipAddress"]
    nic = resource("networkInterfaces")
    private = nic["properties"]["ipConfigurations"][0]["properties"]
    assert private["privateIPAddress"] == backend_ip and "publicIPAddress" not in private
    vm = resource("virtualMachines")["properties"]
    assert vm["networkProfile"]["networkInterfaces"][0]["id"] == nic["id"]
    assert vm["osProfile"]["linuxConfiguration"]["disablePasswordAuthentication"]
    assert base64.b64decode(vm["osProfile"]["customData"]).decode().splitlines() == (
        STARTER / "backend-cloud-init.yaml").read_text().splitlines()

    network = resource("virtualNetworks")
    subnets = {network["id"] + "/subnets/" + s["name"]: s["properties"] for s in network["properties"]["subnets"]}
    frontend = subnets[gateway["gatewayIPConfigurations"][0]["properties"]["subnet"]["id"]]
    backend = subnets[private["subnet"]["id"]]
    firewall = resource("azureFirewalls")
    collection, = firewall["properties"]["networkRuleCollections"]
    rule, = collection["properties"]["rules"]
    assert collection["properties"]["action"]["type"] == "Allow" and rule["protocols"] == ["TCP"]
    assert rule["sourceAddresses"] == [frontend["addressPrefix"]]
    assert rule["destinationAddresses"] == [backend_ip] and rule["destinationPorts"] == ["80"]

    routes = [item for item in resources if item["type"].lower().endswith("/routetables/routes")]
    for subnet, allowed in [(frontend, {backend["addressPrefix"]}), (backend, {frontend["addressPrefix"], "0.0.0.0/0"})]:
        attached = [r["properties"] for r in routes if r["id"].startswith(subnet["routeTable"]["id"] + "/routes/")]
        assert {r["addressPrefix"] for r in attached} == allowed
        for route in attached:
            assert route["nextHopType"] == "VirtualAppliance"
            hop = route["nextHopIpAddress"]
            assert firewall["id"] in hop and hop.endswith(".ipConfigurations[0].properties.privateIPAddress]")

    nsg = resource("networkSecurityGroups")
    assert backend["networkSecurityGroup"]["id"] == nsg["id"]
    allow, deny = sorted((r["properties"] for r in nsg["properties"]["securityRules"]), key=lambda r: r["priority"])
    assert allow["direction"] == "Inbound" and allow["access"] == "Allow" and allow["protocol"] == "Tcp"
    assert allow["sourceAddressPrefix"] == frontend["addressPrefix"] and allow["destinationAddressPrefix"] == backend_ip
    assert allow["destinationPortRange"] == "80"
    assert deny["direction"] == "Inbound" and deny["access"] == "Deny"
    assert all(deny[field] == "*" for field in ("protocol", "destinationAddressPrefix", "destinationPortRange", "sourceAddressPrefix", "sourcePortRange"))

    def decision(path, proxy_source, port):
        if path.startswith(blocked_path):
            return "WAF block"
        if (ipaddress.ip_address(proxy_source) not in ipaddress.ip_network(rule["sourceAddresses"][0])
                or str(port) not in rule["destinationPorts"]):
            return "firewall deny"
        return "backend"

    assert decision("/", "10.0.1.7", 80) == "backend"
    assert decision("/blocked", "10.0.1.7", 80) == "WAF block"
    assert decision("/", "10.0.1.7", 443) == "firewall deny"
    assert decision("/", "10.0.9.7", 80) == "firewall deny"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    key = (STARTER.parents[1] / "scripts/fixtures/terraform-test.pub").read_text().strip()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        for variant in ("bicep", "AVM_Bicep"):
            subprocess.run([args.bicep, "build", str(STARTER / variant / "main.bicep"),
                            "--outfile", str(work / "template.json")], check=True)
            for inspected in (False, True):
                params = work / "path.bicepparam"
                params.write_text("using './template.json'\n" + (f"param inspectedBackendSshPublicKey = '{key}'\n" if inspected else ""), encoding="utf-8")
                subprocess.run([args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                                "--resource-group", "test", "--subscription-id", "00000000-0000-0000-0000-000000000003"], check=True)
                resources = json.loads((work / "path.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
                if inspected:
                    verify(resources)
                else:
                    assert all("azureFirewalls" not in r["type"] and "virtualMachines" not in r["type"] for r in resources)
                print(variant, "inspected traffic and return routes passed" if inspected else "standalone gateway passed")


if __name__ == "__main__":
    main()
