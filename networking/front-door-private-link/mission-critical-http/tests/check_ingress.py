"""Evaluate two independent regional deployments and test their stateless handlers across ingress changes."""
import argparse
from contextlib import ExitStack
import http.client
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HANDLER = ROOT.parents[1] / "front-door-waf/regional-private-origins/origin.cjs"
SUB = "00000000-0000-0000-0000-000000000001"
CERT = f"/subscriptions/{SUB}/resourceGroups/keys/providers/Microsoft.KeyVault/vaults/certs/secrets/app"
IDENTITY = f"/subscriptions/{SUB}/resourceGroups/keys/providers/Microsoft.ManagedIdentity/userAssignedIdentities/reader"
HOST = "app.example.com"


def snapshot(cli, temp, part, rg, values, error=None):
    template = temp / (part + ".json")
    if not template.exists():
        subprocess.run([cli, "build", str(ROOT / part / "bicep/main.bicep"), "--outfile", str(template)], check=True)
    params = temp / "test.bicepparam"
    params.write_text(f"using './{part}.json'\n" + "".join(
        f"param {key} = json('{json.dumps(value)}')\n" for key, value in values.items()), encoding="utf-8")
    result = subprocess.run([cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", rg,
                             "--location", "eastus2", "--subscription-id", SUB], capture_output=True, text=True)
    if error:
        assert result.returncode and error in result.stderr + result.stdout, result.stderr + result.stdout
        return
    assert result.returncode == 0, result.stderr + result.stdout
    return json.loads((temp / "test.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]


def resources(graph, name):
    return [r for r in graph if r["type"].split("/")[-1].lower() == name.lower()]


def verify_stamp(graph, region):
    site, = resources(graph, "sites")
    gw, = resources(graph, "applicationGateways")
    waf, = resources(graph, "ApplicationGatewayWebApplicationFirewallPolicies")
    pe, = resources(graph, "privateEndpoints")
    group, = resources(graph, "privateDnsZoneGroups")
    link, = resources(graph, "virtualNetworkLinks")
    zone, = resources(graph, "privateDnsZones")
    pip, = resources(graph, "publicIPAddresses")
    assert site["location"] == gw["location"] == pip["location"] == region
    sp = site["properties"]
    assert sp["httpsOnly"] and not sp["clientAffinityEnabled"] and sp["publicNetworkAccess"] == "Disabled"
    assert pe["properties"]["privateLinkServiceConnections"][0]["properties"] == {"privateLinkServiceId": site["id"], "groupIds": ["sites"]}
    assert group["id"].startswith(pe["id"]) and group["properties"]["privateDnsZoneConfigs"][0]["properties"]["privateDnsZoneId"] == zone["id"]
    assert zone["name"] == "privatelink.azurewebsites.net" and link["id"].startswith(zone["id"])
    vnet = link["properties"]["virtualNetwork"]["id"]
    gp = gw["properties"]
    assert gp["gatewayIPConfigurations"][0]["properties"]["subnet"]["id"] == vnet + "/subnets/gateway"
    assert pe["properties"]["subnet"]["id"] == vnet + "/subnets/origins"
    assert gp["firewallPolicy"]["id"] == waf["id"] and waf["properties"]["policySettings"]["mode"] == "Prevention"
    block, = waf["properties"]["customRules"]
    assert block["action"] == "Block" and block["matchConditions"][0]["matchValues"] == ["/waf-check"]
    assert gp["sku"]["tier"] == "WAF_v2" and gp["autoscaleConfiguration"]["minCapacity"] >= 2
    assert gp["frontendIPConfigurations"][0]["properties"]["publicIPAddress"]["id"] == pip["id"]
    listener = gp["httpListeners"][0]["properties"]
    assert listener["hostName"] == HOST and listener["protocol"] == "Https" and listener["sslCertificate"]["id"].endswith("/listener")
    certificate_uri = gp["sslCertificates"][0]["properties"]["keyVaultSecretId"]
    assert certificate_uri == "https://certs.vault.azure.net/secrets/app", certificate_uri
    settings = gp["backendHttpSettingsCollection"][0]["properties"]
    assert settings["protocol"] == "Https" and settings["pickHostNameFromBackendAddress"] and settings["cookieBasedAffinity"] == "Disabled"
    assert gp["probes"][0]["properties"]["match"]["statusCodes"] == ["200"] and gp["probes"][0]["properties"]["path"] == "/health"
    assert site["id"] in gp["backendAddressPools"][0]["properties"]["backendAddresses"][0]["fqdn"]
    log, = resources(graph, "diagnosticSettings")
    assert log["id"].startswith(gw["id"]) and len(log["properties"]["logs"]) == 2
    inputs = {"site_id": site["id"], "region": region, "hostname": site["name"] + ".azurewebsites.net",
              "gateway_public_ip_id": pip["id"]}
    return inputs, {s["name"]: s["value"] for s in sp["siteConfig"]["appSettings"]}


def verify_global(graph, stamps, mode):
    profiles = {p["properties"]["trafficRoutingMethod"]: p for p in resources(graph, "trafficManagerProfiles")}
    parent = profiles["Weighted"]["properties"]
    regional = profiles["Performance"]
    edge, gateways = parent["endpoints"]
    assert [e["properties"]["weight"] for e in [edge, gateways]] == [99, 1]
    assert [e["properties"]["endpointStatus"] for e in (edge, gateways)] == {
        "edge": ["Enabled", "Disabled"], "canary": ["Enabled", "Enabled"], "gateways": ["Disabled", "Enabled"]}[mode]
    assert edge["properties"]["alwaysServe"] == "Enabled" and resources(graph, "afdEndpoints")[0]["id"] in edge["properties"]["target"]
    assert gateways["properties"]["targetResourceId"] == regional["id"] and gateways["properties"]["minChildEndpoints"] == 1
    assert {e["name"]: e["properties"]["targetResourceId"] for e in regional["properties"]["endpoints"]} == {
        key: stamp["gateway_public_ip_id"] for key, stamp in stamps.items()}
    assert parent["dnsConfig"]["ttl"] == 30
    monitor = regional["properties"]["monitorConfig"]
    assert monitor["customHeaders"] == [{"name": "Host", "value": HOST}] and monitor["path"] == "/health" and monitor["protocol"] == "HTTPS"
    origins = {r["name"].split("/")[-1]: r["properties"] for r in resources(graph, "origins")}
    assert set(origins) == set(stamps)
    for key, origin in origins.items():
        assert origin["sharedPrivateLinkResource"]["privateLink"]["id"] == stamps[key]["site_id"]
        assert origin["hostName"] == stamps[key]["hostname"] == origin["originHostHeader"] and origin["enforceCertificateNameCheck"]
    group, = resources(graph, "originGroups")
    assert group["properties"]["sessionAffinityState"] == "Disabled"
    route, = resources(graph, "routes")
    domain, = resources(graph, "customDomains")
    secret, = resources(graph, "secrets")
    security, = resources(graph, "securityPolicies")
    assert secret["properties"]["parameters"]["secretSource"]["id"] == CERT and secret["properties"]["parameters"]["useLatestVersion"]
    assert domain["properties"]["tlsSettings"]["secret"]["id"] == secret["id"] and domain["properties"]["hostName"] == HOST
    assert route["properties"]["customDomains"] == [{"id": domain["id"]}] and "cacheConfiguration" not in route["properties"]
    assert route["properties"]["originGroup"]["id"] == group["id"] and route["properties"]["forwardingProtocol"] == "HttpsOnly"
    assert {"id": domain["id"]} in security["properties"]["parameters"]["associations"][0]["domains"]
    assert len(resources(graph, "diagnosticSettings")) == 3
    return group["properties"]


def exercise_handlers(node, settings, config):
    procs, ports = {}, {}

    def stop(key):
        proc = procs.pop(key, None)
        if proc:
            proc.terminate()
            proc.wait(timeout=10)
            proc.stdout.close()

    def start(key, ready=True):
        env = {**os.environ, **settings[key], "BIND_HOST": "127.0.0.1", "PORT": "0", "ORIGIN_READY": str(ready).lower()}
        proc = subprocess.Popen([node, str(HANDLER)], env=env, stdout=subprocess.PIPE, text=True)
        procs[key] = proc
        ports[key] = int(proc.stdout.readline().strip().split()[-1])

    def request(key, method, path):
        conn = http.client.HTTPConnection("127.0.0.1", ports[key], timeout=2)
        try:
            conn.request(method, path, headers={"Host": HOST, "Cookie": "session=retained-across-stamps"})
            response = conn.getresponse()
            assert not response.getheader("Set-Cookie") and response.getheader("Cache-Control") == "no-store"
            return response.status, response.read()
        finally:
            conn.close()

    probe = config["healthProbeSettings"]
    load = config["loadBalancingSettings"]
    history = {key: [] for key in settings}

    def sample():
        for key in settings:
            status, _ = request(key, probe["probeRequestType"], probe["probePath"])
            history[key] = (history[key] + [status == 200])[-load["sampleSize"]:]

    def serve(expected):
        selected = next(key for key in ("primary", "secondary") if sum(history[key]) >= load["successfulSamplesRequired"])
        assert selected == expected
        status, body = request(selected, "GET", "/")
        assert status == 200 and json.loads(body)["role"] == settings[expected]["ORIGIN_ROLE"]

    with ExitStack() as cleanup:
        for key in settings:
            cleanup.callback(stop, key)
            start(key)
        for _ in range(load["sampleSize"]):
            sample()
        serve("primary")
        stop("primary")
        start("primary", ready=False)
        for _ in range(load["sampleSize"]):
            sample()
        serve("secondary")
        # The independent regional path probes the same local readiness endpoint.
        assert [request(k, "GET", "/health")[0] for k in ("primary", "secondary")] == [503, 200]
        stop("primary")
        start("primary")
        for _ in range(load["successfulSamplesRequired"]):
            sample()
        serve("primary")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--node", default="node")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        temp = Path(scratch)
        stamps, settings = {}, {}
        for role, region in [("primary", "eastus2"), ("secondary", "westus2")]:
            name = "mc-" + role
            inputs = dict(name=name, location=region, listenerHost=HOST, certificateIdentityId=IDENTITY,
                          certificateSecretUri="https://certs.vault.azure.net/secrets/app")
            site, config = verify_stamp(snapshot(args.bicep, temp, "regional", name, inputs), region)
            stamps[role], settings[role] = site, config
        snapshot(args.bicep, temp, "regional", name, {**inputs, "certificateSecretUri": inputs["certificateSecretUri"] + "/version"},
                 error="versionless")
        common = dict(nameSuffix="test0123", listenerHost=HOST, certificateIdentityId=IDENTITY, certificateResourceId=CERT)
        for mode in ("edge", "canary", "gateways"):
            graph = snapshot(args.bicep, temp, "global", "global", {**common, "stampInputs": stamps, "trafficMode": mode})
            config = verify_global(graph, stamps, mode)
        snapshot(args.bicep, temp, "global", "global", {**common, "stampInputs": dict.fromkeys(stamps, stamps["primary"])},
                 error="distinct")
        exercise_handlers(args.node, settings, config)
        print("Validated two isolated stamps, three ingress modes, private TLS paths, disallowed inputs and cookie-preserving origin failover/recovery.")


if __name__ == "__main__":
    main()
