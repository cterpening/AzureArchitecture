"""Check the Bicep topology and exercise its probe settings against two running origin handlers."""
import argparse
import base64
from collections import deque
from contextlib import ExitStack
import http.client
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]


def verify(resources):
    def kind(name):
        return [r for r in resources if r["type"].split("/")[-1].lower() == name.lower()]

    profile, = kind("profiles")
    endpoint, = kind("afdEndpoints")
    group, = kind("originGroups")
    route, = kind("routes")
    security, = kind("securityPolicies")
    waf, = kind("frontDoorWebApplicationFirewallPolicies")
    assert profile["sku"]["name"] == "Premium_AzureFrontDoor"
    assert endpoint["id"].startswith(profile["id"] + "/afdEndpoints/") and route["id"].startswith(endpoint["id"] + "/routes/")
    assert route["properties"]["originGroup"]["id"] == group["id"] and not route["properties"].get("cacheConfiguration")
    assert route["properties"]["forwardingProtocol"] == "HttpsOnly" and route["properties"]["httpsRedirect"] == "Enabled"
    assert route["properties"]["patternsToMatch"] == ["/*"]
    protection = security["properties"]["parameters"]
    assert protection["wafPolicy"]["id"] == waf["id"]
    assert protection["associations"] == [{"domains": [{"id": endpoint["id"]}], "patternsToMatch": ["/*"]}]
    assert waf["properties"]["policySettings"] == {"enabledState": "Enabled", "mode": "Prevention"}
    managed, = waf["properties"]["managedRules"]["managedRuleSets"]
    assert managed == {"ruleSetType": "Microsoft_DefaultRuleSet", "ruleSetVersion": "2.1", "ruleSetAction": "Block"}
    check, = waf["properties"]["customRules"]["rules"]
    assert check["action"] == "Block" and check["matchConditions"] == [
        {"matchVariable": "RequestUri", "operator": "EndsWith", "matchValue": ["/waf-check"]}]

    sites = {app["id"]: app for app in kind("sites")}
    plans = {plan["id"]: plan for plan in kind("serverfarms")}
    assert len(sites) == len(plans) == 2
    origins = {}
    for r in kind("origins"):
        assert r["id"].startswith(group["id"] + "/origins/")
        props = r["properties"]
        link = props["sharedPrivateLinkResource"]
        site = sites[link["privateLink"]["id"]]
        role = r["id"].split("/")[-1]
        assert link["groupId"] == "sites" and link["privateLinkLocation"] == site["location"]
        assert site["properties"]["publicNetworkAccess"] == "Disabled" and site["properties"]["httpsOnly"]
        assert plans[site["properties"]["serverFarmId"]]["location"] == site["location"]
        assert props["enabledState"] == "Enabled" and props["enforceCertificateNameCheck"]
        assert props["originHostHeader"] == props["hostName"] and site["id"] in props["hostName"]
        config = site["properties"]["siteConfig"]
        settings = {s["name"]: s["value"] for s in config["appSettings"]}
        assert (settings["ORIGIN_ROLE"], settings["DEPLOYMENT_REGION"]) == (role, site["location"])
        payload = re.fullmatch(r"printf '%s' '([A-Za-z0-9+/=]+)' \| base64 -d > /tmp/regional-origin.cjs && exec node /tmp/regional-origin.cjs", config["appCommandLine"])
        assert payload and base64.b64decode(payload.group(1)).decode().splitlines() == (ROOT / "origin.cjs").read_text().splitlines()
        origins[role] = (props["priority"], settings)
    assert {k: v[0] for k, v in origins.items()} == {"primary": 1, "secondary": 2}
    assert origins["primary"][1]["DEPLOYMENT_REGION"] != origins["secondary"][1]["DEPLOYMENT_REGION"]
    probe = group["properties"]["healthProbeSettings"]
    load = group["properties"]["loadBalancingSettings"]
    assert probe == {"probePath": "/health", "probeProtocol": "Https", "probeRequestType": "HEAD", "probeIntervalInSeconds": 30}
    assert (load["sampleSize"], load["successfulSamplesRequired"]) == (4, 3)
    diag, = kind("diagnosticSettings")
    workspace, = kind("workspaces")
    assert diag["id"].startswith(profile["id"] + "/providers/Microsoft.Insights/")
    assert diag["properties"]["workspaceId"] == workspace["id"]
    assert {r["category"] for r in diag["properties"]["logs"] if r["enabled"]} == {
        "FrontDoorAccessLog", "FrontDoorHealthProbeLog", "FrontDoorWebApplicationFirewallLog",
    }
    return origins, probe, load


def exercise_origins(node, origins, probe, load):
    running = {}
    ports = {}
    history = {key: deque(maxlen=load["sampleSize"]) for key in origins}

    def stop(role):
        process = running.pop(role, None)
        if process:
            process.terminate()
            process.wait(timeout=10)
            process.stdout.close()

    def start(role, healthy=True):
        env = dict(os.environ, **origins[role][1])
        env.update(PORT="0", BIND_HOST="127.0.0.1", ORIGIN_READY="true" if healthy else "false")
        process = subprocess.Popen([node, str(ROOT / "origin.cjs")], env=env, stdout=subprocess.PIPE, text=True)
        running[role] = process
        ports[role] = int(process.stdout.readline().strip().split()[-1])

    def request(role, method, path):
        client = http.client.HTTPConnection("127.0.0.1", ports[role], timeout=3)
        try:
            client.request(method, path)
            reply = client.getresponse()
            return reply.status, reply.read()
        finally:
            client.close()

    def sample():
        for role in origins:
            try:
                status, body = request(role, probe["probeRequestType"], probe["probePath"])
                assert body == b""
            except OSError:
                status = 0
            history[role].append(status == 200)

    def serves(expected):
        eligible = [role for role in origins if sum(history[role]) >= load["successfulSamplesRequired"]]
        chosen = min(eligible, key=lambda role: origins[role][0])
        assert chosen == expected
        status, body = request(chosen, "GET", "/")
        assert status == 200 and json.loads(body)["role"] == expected

    with ExitStack() as cleanup:
        for role in origins:
            cleanup.callback(stop, role)
            start(role)
        for _ in range(load["sampleSize"]):
            sample()
        serves("primary")
        stop("secondary")
        sample()
        sample()
        serves("primary")
        start("secondary")
        for _ in range(load["successfulSamplesRequired"]):
            sample()
        stop("primary")
        start("primary", healthy=False)
        sample()
        serves("primary")
        sample()
        serves("secondary")
        stop("primary")
        start("primary")
        for _ in range(load["successfulSamplesRequired"]):
            sample()
        serves("primary")
    print("Validated both private origin graphs, secondary outage, primary failure, and primary recovery.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--node", default="node")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        subprocess.run([args.bicep, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(work / "template.json")], check=True)
        params = work / "regional.bicepparam"
        inputs = "using './template.json'\nparam nameSuffix = 'test0123'\n"
        params.write_text(inputs, encoding="utf-8")
        command = [args.bicep, "snapshot", str(params), "--mode", "overwrite", "--location", "eastus2",
                   "--resource-group", "test", "--subscription-id", "00000000-0000-0000-0000-000000000001"]
        subprocess.run(command, check=True)
        result = json.loads((work / "regional.snapshot.json").read_text(encoding="utf-8-sig"))
        exercise_origins(args.node, *verify(result["predictedResources"]))
        params.write_text(inputs + "param regions = ['eastus2', 'eastus2']\n", encoding="utf-8")
        reject = subprocess.run(command, capture_output=True, text=True)
        assert reject.returncode and "two distinct" in reject.stdout + reject.stderr


if __name__ == "__main__":
    main()
