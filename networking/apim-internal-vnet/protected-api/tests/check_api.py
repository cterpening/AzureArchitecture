"""Evaluate the Azure protection boundaries, and exercise their path and credential contracts locally."""
import argparse
import base64
import ipaddress
import json
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
HOST = "api.example.com"


def snapshot(cli, work, countries, reject=False):
    template = work / "azure.json"
    if not template.exists():
        subprocess.run([cli, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(template)], check=True)
    values = dict(name="testapi0123", location="eastus2", listenerHost=HOST, publisherEmail="platform@example.com",
                  certificateIdentityId=f"/subscriptions/{SUB}/resourceGroups/keys/providers/Microsoft.ManagedIdentity/userAssignedIdentities/reader",
                  certificateSecretUri="https://certs.vault.azure.net/secrets/api", blockedCountries=countries, enableIpDdosProtection=bool(countries))
    params = work / "api.bicepparam"
    params.write_text("using './azure.json'\n" + "".join(
        f"param {k} = json('{json.dumps(v)}')\n" for k, v in values.items()), encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "api", "--location", "eastus2",
                             "--subscription-id", SUB], capture_output=True, text=True)
    if reject:
        assert result.returncode and "country codes" in result.stderr + result.stdout
        return
    assert result.returncode == 0, result.stderr + result.stdout
    return json.loads((work / "api.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def verify(graph, countries):
    def kind(k):
        return [r for r in graph if r["type"].split("/")[-1].lower() == k.lower()]
    gw, = kind("applicationGateways")
    waf, = kind("ApplicationGatewayWebApplicationFirewallPolicies")
    apim, = kind("service")
    app, = kind("sites")
    vnet, = kind("virtualNetworks")
    assert kind("publicIPAddresses")[0]["properties"]["ddosSettings"]["protectionMode"] == ("Enabled" if countries else "VirtualNetworkInherited")
    subnets = {s["name"]: s["properties"] for s in vnet["properties"]["subnets"]}
    nsgs = {r["id"]: r["properties"]["securityRules"] for r in kind("networkSecurityGroups")}
    def permit(subnet, source, port):
        rules = sorted(nsgs[subnets[subnet]["networkSecurityGroup"]["id"]], key=lambda r: r["properties"]["priority"])
        for rule in rules:
            p = rule["properties"]
            src = p["sourceAddressPrefix"]
            if p["destinationPortRange"] != str(port):
                continue
            if src == "*" or src == source or ("/" in src and ipaddress.ip_address(source) in ipaddress.ip_network(src)):
                return p["access"] == "Allow"
        raise AssertionError("No explicit boundary rule covers the fixture")
    assert permit("privateEndpoints", "10.40.1.8", 443)
    assert not permit("privateEndpoints", "10.40.0.8", 443) and not permit("privateEndpoints", "10.40.3.8", 443)
    assert permit("apim", "10.40.0.8", 443) and permit("apim", "10.40.3.8", 443) and not permit("apim", "10.40.2.8", 443)
    assert subnets["privateEndpoints"]["privateEndpointNetworkPolicies"] == "NetworkSecurityGroupEnabled"
    assert apim["properties"]["virtualNetworkType"] == "Internal" and apim["properties"]["virtualNetworkConfiguration"]["subnetResourceId"] == vnet["id"] + "/subnets/apim"
    assert app["properties"]["publicNetworkAccess"] == "Disabled" and app["properties"]["httpsOnly"]
    pe, = kind("privateEndpoints")
    assert pe["properties"]["subnet"]["id"] == vnet["id"] + "/subnets/privateEndpoints"
    assert pe["properties"]["privateLinkServiceConnections"][0]["properties"]["privateLinkServiceId"] == app["id"]
    app_zone, api_zone = sorted(kind("privateDnsZones"), key=lambda r: "azurewebsites" not in r["name"])
    assert app_zone["name"] == "privatelink.azurewebsites.net" and api_zone["name"] == apim["name"] + ".azure-api.net"
    assert {link["id"].split("/virtualNetworkLinks/")[0] for link in kind("virtualNetworkLinks") if link["properties"]["virtualNetwork"]["id"] == vnet["id"]} == {app_zone["id"], api_zone["id"]}
    record, = kind("A")
    assert record["id"].startswith(api_zone["id"]) and "privateIPAddresses" in str(record["properties"]["aRecords"])
    gp = gw["properties"]
    assert gp["firewallPolicy"]["id"] == waf["id"] and waf["properties"]["policySettings"]["mode"] == "Prevention"
    rules = {r["name"]: r for r in waf["properties"]["customRules"]}
    block, = rules["BlockAcceptancePath"]["matchConditions"]
    assert rules["BlockAcceptancePath"]["action"] == "Block" and block["matchValues"] == ["/waf-check"]
    assert bool(countries) == ("BlockedCountries" in rules)
    if countries:
        geo, = rules["BlockedCountries"]["matchConditions"]
        assert geo["operator"] == "GeoMatch" and geo["matchValues"] == countries
    assert {r["ruleSetType"] for r in waf["properties"]["managedRules"]["managedRuleSets"]} == {"OWASP", "Microsoft_BotManagerRuleSet"}
    listener = gp["httpListeners"][0]["properties"]
    assert listener["hostName"] == HOST and listener["protocol"] == "Https" and listener["sslCertificate"]["id"].endswith("/listener")
    routes = gp["urlPathMaps"][0]["properties"]
    pools = {r["name"]: r["properties"]["backendAddresses"] for r in gp["backendAddressPools"]}
    assert pools[routes["defaultBackendAddressPool"]["id"].split("/")[-1]] == []
    rule, = routes["pathRules"]
    assert rule["properties"]["paths"] == ["/external/*"] and pools[rule["properties"]["backendAddressPool"]["id"].split("/")[-1]] == [{"fqdn": api_zone["name"]}]
    assert gp["probes"][0]["properties"]["path"] == "/status-0123456789abcdef"
    assert gp["backendHttpSettingsCollection"][0]["properties"]["protocol"] == "Https"
    assert gp["requestRoutingRules"][0]["properties"]["urlPathMap"]["id"].endswith("/public-paths")
    contract = {}
    apis = {r["id"]: r["properties"] for r in kind("apis")}
    for subscription in kind("subscriptions"):
        scoped = subscription["properties"]["scope"]
        api = apis[scoped]
        api_path = api["path"]
        assert api["protocols"] == ["https"] and api["subscriptionRequired"] and app["id"] in api["serviceUrl"]
        assert subscription["properties"]["state"] == "active" and not subscription["properties"]["allowTracing"]
        op, = [r["properties"] for r in kind("operations") if r["id"].startswith(scoped + "/operations/")]
        assert op["method"] == "GET" and op["urlTemplate"] == "/status"
        doc, = [r["properties"]["value"] for r in kind("policies") if r["id"].startswith(scoped + "/policies/")]
        policy = ET.fromstring(doc).find("inbound")
        assert policy.find("set-header").attrib == {"name": "Ocp-Apim-Subscription-Key", "exists-action": "delete"}
        assert policy.find("set-query-parameter").attrib == {"name": "subscription-key", "exists-action": "delete"}
        assert policy.find("rate-limit-by-key").attrib["counter-key"] == "@(context.Subscription.Id)"
        assert policy.find("rewrite-uri").attrib == {"template": f"/{api_path}/status", "copy-unmatched-params": "false"}
        contract[api_path] = ("/" + api_path + op["urlTemplate"], policy.find("rewrite-uri").attrib["template"])
    assert set(contract) == {"external", "internal"}
    encoded = re.search(r"'([A-Za-z0-9+/=]{100,})'", app["properties"]["siteConfig"]["appCommandLine"])
    assert encoded and base64.b64decode(encoded.group(1)).decode().splitlines() == (ROOT / "backend.cjs").read_text().splitlines()
    assert {d["id"].split("/providers/Microsoft.Insights/")[0] for d in kind("diagnosticSettings")} == {apim["id"], gw["id"]}
    return contract, block["matchValues"][0], rule["properties"]["paths"][0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--openssl", default="openssl")
    parser.add_argument("--traffic-test", action="store_true")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        work = Path(scratch)
        contract, blocked, published = verify(snapshot(args.bicep, work, []), [])
        verify(snapshot(args.bicep, work, ["DE", "CA"]), ["DE", "CA"])
        snapshot(args.bicep, work, ["invalid"], reject=True)
        print("Validated WAF, public sink, private DNS, both NSGs, scoped subscriptions and backend policy rewrites.")
        if args.traffic_test:
            from exercise_traffic import exercise
            exercise(work, args.openssl, contract, blocked, published)


if __name__ == "__main__":
    main()
