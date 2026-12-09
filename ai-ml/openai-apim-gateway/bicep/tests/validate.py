"""Offline API Management policy, compiled ARM and deployment snapshot checks."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[2]


def cli(binary, *args):
    proc = subprocess.run([binary, *map(str, args)], capture_output=True, text=True)
    if proc.returncode or "warning " in proc.stderr.lower():
        raise RuntimeError(proc.stderr or proc.stdout)


def policy_contract(xml, limit):
    root = ET.fromstring(xml)
    assert [s.tag for s in root] == ["inbound", "backend", "outbound", "on-error"]
    inbound = root.find("inbound")
    assert [p.tag for p in inbound] == ["base", "rate-limit-by-key", "llm-token-limit", "set-header", "set-query-parameter", "set-header"]
    rate = inbound.find("rate-limit-by-key").attrib
    assert (rate["calls"], rate["renewal-period"], rate["counter-key"]) == ("60", "60", "@(context.Subscription.Id)")
    assert rate["increment-condition"] == "@(context.Response.StatusCode >= 200 && context.Response.StatusCode < 300)"
    tokens = inbound.find("llm-token-limit").attrib
    assert tokens["tokens-per-minute"] == str(limit) and tokens["counter-key"] == rate["counter-key"]
    assert tokens["remaining-tokens-header-name"] == "x-remaining-tokens"
    header, = [p for p in inbound.findall("set-header") if p.get("name") == "api-key"]
    assert header.get("exists-action") == "override" and header.findtext("value") == "{{openai-api-key}}"
    assert inbound.find("set-header[@name='Ocp-Apim-Subscription-Key']").get("exists-action") == "delete"
    assert inbound.find("set-query-parameter[@name='subscription-key']").get("exists-action") == "delete"


def evaluate(binary, directory, name, params):
    data = directory / f"{name}.json"
    data.write_text(json.dumps(params), encoding="utf-8")
    source = directory / f"{name}.bicepparam"
    source.write_text("using './main.bicep'\n" + "".join(
        f"param {key} = loadJsonContent('./{data.name}').{key}\n" for key in params
    ), encoding="utf-8")
    cli(binary, "snapshot", source, "--mode", "overwrite", "--resource-group", "rg-tests", "--location", "eastus",
        "--subscription-id", "00000000-0000-0000-0000-000000000001", "--tenant-id", "00000000-0000-0000-0000-000000000002")
    snap = json.loads((directory / f"{name}.snapshot.json").read_text())
    assert not snap["diagnostics"], snap["diagnostics"]
    return snap["predictedResources"]


def check(resources, enabled, content, limit):
    def of_type(type_name):
        return [r for r in resources if r["type"] == type_name]

    apim = "Microsoft.ApiManagement/service"
    assert not of_type(apim + "/apis/operations/policies")
    assert len(of_type("Microsoft.CognitiveServices/accounts/deployments")) == 1
    api, = of_type(apim + "/apis")
    assert api["properties"]["path"] == "openai" and api["properties"]["subscriptionRequired"]
    assert "Microsoft.CognitiveServices/accounts" in api["properties"]["serviceUrl"] and "'/openai'" in api["properties"]["serviceUrl"]
    operation, = of_type(apim + "/apis/operations")
    op = operation["properties"]
    assert operation["name"].endswith("/chatcompletions_create")
    assert (op["method"], op["urlTemplate"]) == ("POST", "/deployments/{deployment-id}/chat/completions")
    assert op["templateParameters"] == [{"name": "deployment-id", "type": "string", "required": True}]
    assert op["request"]["queryParameters"] == [{"name": "api-version", "type": "string", "required": True}]
    named, = [r for r in of_type(apim + "/namedValues") if r["properties"]["displayName"] == "openai-api-key"]
    assert named["properties"]["secret"] and "secrets/openai-api-key" in named["properties"]["keyVault"]["secretIdentifier"]
    role, = of_type("Microsoft.Authorization/roleAssignments")
    assert role["properties"]["roleDefinitionId"].endswith("/4633458b-17de-408a-b874-0445c86b69e6")
    stored, = of_type("Microsoft.KeyVault/vaults/secrets")
    assert stored["name"].endswith("/openai-api-key")
    policy, = of_type(apim + "/apis/policies")
    xml = policy["properties"]["value"]
    policy_contract(xml, limit)
    assert xml == (ROOT / "gateway-policy.xml").read_text().replace("__TOKEN_LIMIT__", str(limit))
    counts = {apim + "/apis/diagnostics": 1, apim + "/loggers": 1, "Microsoft.Insights/diagnosticSettings": 2,
              "Microsoft.Insights/components": 1, "Microsoft.OperationalInsights/workspaces": 1,
              "Microsoft.OperationalInsights/workspaces/savedSearches": 2}
    assert all(len(of_type(k)) == (v if enabled else 0) for k, v in counts.items())
    if not enabled:
        return
    ds, = [r for r in of_type("Microsoft.Insights/diagnosticSettings") if "/Microsoft.ApiManagement/service/" in r["id"]]
    assert ds["properties"]["logAnalyticsDestinationType"] == "Dedicated"
    assert {l["category"] for l in ds["properties"]["logs"] if l["enabled"]} == {"GatewayLlmLogs", "GatewayLogs"}
    diag, = of_type(apim + "/apis/diagnostics")
    logger, = of_type(apim + "/loggers")
    config = diag["properties"]
    assert config["loggerId"] == logger["id"] and logger["properties"]["loggerType"] == "azureMonitor"
    assert config["sampling"]["percentage"] == 100 and not config["logClientIp"]
    captured = {"messages": "all", "maxSizeInBytes": 4096}
    expected = {"logs": "enabled", **({"requests": captured, "responses": captured} if content else {})}
    assert config["largeLanguageModel"] == expected
    for stage in ("frontend", "backend"):
        assert config[stage]["request"]["dataMasking"]["queryParams"] == [{"value": "subscription-key", "mode": "Hide"}]
        for flow in ("request", "response"):
            assert config[stage][flow]["body"]["bytes"] == 0 and config[stage][flow]["headers"] == []
    for saved in of_type("Microsoft.OperationalInsights/workspaces/savedSearches"):
        name = saved["name"].split("/openai-")[1]
        assert saved["properties"]["query"] == (ROOT / "queries" / f"{name}.kql").read_text()


def check_external(resources, tenant, audience, client):
    def named(suffix):
        result, = [r for r in resources if r["name"].endswith(suffix)]
        return result

    api = named("/azure-openai-entra")["properties"]
    assert api["path"] == "openai-entra" and api["subscriptionRequired"] is False
    operation = named("/azure-openai-entra/chatcompletions_create")["properties"]
    assert operation["method"] == "POST" and operation["urlTemplate"] == "/deployments/gpt-4o/chat/completions"
    role, = [r for r in resources if r["type"] == "Microsoft.Authorization/roleAssignments"
             and r["properties"]["roleDefinitionId"].endswith("/5e0bd9bd-7b93-4f28-af87-19fc36ad61bd")]
    assert "/providers/Microsoft.CognitiveServices/accounts/" in role["id"]
    root = ET.fromstring(named("/azure-openai-entra/policy")["properties"]["value"])
    inbound = root.find("inbound")
    assert inbound[1].tag == "validate-azure-ad-token"
    validation = inbound[1]
    assert validation.attrib["tenant-id"] == tenant
    assert validation.attrib["header-name"] == "Authorization" and validation.attrib["failed-validation-httpcode"] == "401"
    assert validation.findtext("client-application-ids/application-id") == client
    assert validation.findtext("audiences/audience") == audience
    assert {c.get("name"): c.findtext("value") for c in validation.findall("required-claims/claim")} == {
        "ver": "2.0", "idtyp": "app", "roles": "Model.Invoke"}
    assert inbound.find("rate-limit-by-key").get("counter-key") == f"entra:{tenant}:{client}"
    assert inbound.find("llm-token-limit").get("tokens-per-minute") == "1800"
    assert {(h.get("name"), h.get("exists-action")) for h in inbound.findall("set-header")} == {
        ("Authorization", "delete"), ("api-key", "delete"), ("Ocp-Apim-Subscription-Key", "delete")}
    assert {q.get("name") for q in inbound.findall("set-query-parameter") if q.get("exists-action") == "delete"} == {
        "api-key", "subscription-key"}
    assert inbound[-1].tag == "authentication-managed-identity"
    assert inbound[-1].attrib == {"resource": "https://cognitiveservices.azure.com", "ignore-error": "false"}


def check_routing(resources, config, enabled):
    deployments = {r["name"].split("/")[-1]: r for r in resources
                   if r["type"] == "Microsoft.CognitiveServices/accounts/deployments"}
    assert set(deployments) == {"gpt-4o", "chat-candidate"}
    candidate = deployments["chat-candidate"]
    assert candidate["sku"] == {"name": "Standard", "capacity": config["capacityTpmThousands"]}
    assert candidate["properties"]["model"] == {
        "format": "OpenAI", "name": config["modelName"], "version": config["modelVersion"]}
    assert candidate["id"].rsplit("/", 1)[0] == deployments["gpt-4o"]["id"].rsplit("/", 1)[0]
    policy, = [r for r in resources if r["type"] == "Microsoft.ApiManagement/service/apis/operations/policies"]
    assert policy["name"].endswith("/azure-openai/chatcompletions_create/policy")
    expected = (ROOT / "model-routing-policy.xml").read_text().replace("__CANARY_ENABLED__", str(enabled).lower())
    expected = expected.replace("__CANARY_SUBSCRIPTION__", config["canarySubscriptionId"])
    assert policy["properties"]["value"] == expected
    inbound = ET.fromstring(policy["properties"]["value"]).find("inbound")
    assert [p.tag for p in inbound] == ["base", "choose"]
    reject, canary = inbound.find("choose").findall("when")
    assert reject.find("return-response/set-status").get("code") == "404"
    assert canary.find("rewrite-uri").get("template") == "/deployments/chat-candidate/chat/completions"
    assert canary.find("set-query-parameter").attrib == {"name": "api-version", "exists-action": "override"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    binary = parser.parse_args().bicep
    with tempfile.TemporaryDirectory() as temp:
        temp = Path(temp)
        directory = temp / "bicep"
        directory.mkdir()
        for name in ["gateway-policy.xml", "entra-policy.xml", "model-routing-policy.xml", "http-log-settings.json"]:
            shutil.copyfile(ROOT / name, temp / name)
        shutil.copytree(ROOT / "queries", temp / "queries")
        shutil.copyfile(ROOT / "bicep/main.bicep", directory / "main.bicep")
        arm = directory / "main.json"
        cli(binary, "build", directory / "main.bicep", "--outfile", arm)
        decl = json.loads(arm.read_text())["resources"]
        assert {"apimKvRole", "backendSecret"} <= set(decl["namedValueKey"]["dependsOn"])
        assert "namedValueKey" in decl["apiPolicy"]["dependsOn"]
        assert "apimInferenceRole" in decl["entraPolicy"]["dependsOn"]
        assert "entraPolicy" in decl["entraChat"]["dependsOn"]
        assert {"modelRoutingPolicy", "gpt4Deployment"} <= set(decl["candidateDeployment"]["dependsOn"])
        sample = {k:v["value"] for k, v in json.loads((ROOT / "bicep/parameters.example.json").read_text())["parameters"].items()}
        check(evaluate(binary, directory, "sample", sample), True, False, 10000)
        check(evaluate(binary, directory, "content", {**sample, "captureMessageContent": True, "tokenLimitPerMinute": 2500}), True, True, 2500)
        check(evaluate(binary, directory, "disabled", {**sample, "enableMonitoring": False, "captureMessageContent": True}), False, False, 10000)
        config = {key: f"00000000-0000-0000-0000-0000000000{v}" for key, v in [("tenantId", 11), ("audience", 22), ("clientId", 33)]}
        resources = evaluate(binary, directory, "external", {**sample, "externalEntra": config, "tokenLimitPerMinute": 1800})
        check_external(resources, config["tenantId"], config["audience"], config["clientId"])
        routing = {"modelName": "gpt-5.1", "modelVersion": "2025-11-13", "capacityTpmThousands": 10,
                   "canarySubscriptionId": "00000000-0000-0000-0000-000000000044"}
        check_routing(evaluate(binary, directory, "staged", {**sample, "modelRouting": routing}), routing, False)
        combined = evaluate(binary, directory, "combined", {**sample, "modelRouting": {**routing, "useCandidate": True},
                            "externalEntra": config, "tokenLimitPerMinute": 1800})
        check_routing(combined, routing, True)
        check_external(combined, config["tenantId"], config["audience"], config["clientId"])
        xml = (ROOT / "gateway-policy.xml").read_text().replace("__TOKEN_LIMIT__", "10000")
        try:
            policy_contract(xml.replace("&amp;&amp;", "&&"), 10000)
        except ET.ParseError:
            pass
        else:
            raise AssertionError("Invalid XML escaped the policy check")
    print("Bicep compiled; six ARM snapshots, shared policy assertions and malformed XML negative control passed.")


if __name__ == "__main__":
    main()
