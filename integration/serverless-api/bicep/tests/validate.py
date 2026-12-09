"""Compile and check the Flex host, storage identity, optional monitoring and APIM routes."""
import argparse
from html import escape
import json
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
APIM = "Microsoft.ApiManagement/service"
MONITOR = "[parameters('enableMonitoring')]"
ROUTING = "[parameters('configureApiBackend')]"


def verify(template, sample):
    resources = {r["type"]: r for r in template["resources"]}
    params = template["parameters"]
    variables = template["variables"]
    values = {key: val["value"] for key, val in sample["parameters"].items()}
    defaults = {"functionAppPlanSku": "FC1", "dotnetVersion": "11.0", "enableMonitoring": True,
                "functionAppAlwaysOn": False, "enableCosmosDb": False, "configureApiBackend": True}
    for key, value in defaults.items():
        assert params[key]["defaultValue"] == values[key] == value, key
    assert set(params["dotnetVersion"]["allowedValues"]) == {"10.0", "11.0"}

    plan = resources["Microsoft.Web/serverfarms"]
    app = resources["Microsoft.Web/sites"]
    assert plan["sku"] == {"name": "[parameters('functionAppPlanSku')]", "tier": "FlexConsumption"}
    assert plan["properties"]["reserved"] is True and app["kind"] == "functionapp,linux"
    props = app["properties"]
    assert "Microsoft.Web/serverfarms" in props["serverFarmId"] and props["httpsOnly"] is True
    assert app["identity"]["type"] == "SystemAssigned"
    function = props["functionAppConfig"]
    assert function["runtime"] == {"name": "dotnet-isolated", "version": "[parameters('dotnetVersion')]"}
    scale = function["scaleAndConcurrency"]
    assert (scale["maximumInstanceCount"], scale["instanceMemoryMB"]) == (100, 2048)
    assert params["functionAppAlwaysOn"]["defaultValue"] is False
    assert scale["alwaysReady"] == "[if(parameters('functionAppAlwaysOn'), createArray(createObject('name', 'http', 'instanceCount', 1)), createArray())]"

    container_type = "Microsoft.Storage/storageAccounts/blobServices/containers"
    container = resources[container_type]
    assert container["properties"]["publicAccess"] == "None"
    assert "variables('storageAccountName'), 'default', 'function-releases'" in container["name"]
    deployment = function["deployment"]["storage"]
    assert deployment["type"] == "blobContainer" and deployment["authentication"] == {"type": "SystemAssignedIdentity"}
    assert "primaryEndpoints.blob, 'function-releases'" in deployment["value"]
    assert any(container_type in dep for dep in app["dependsOn"])
    role = resources["Microsoft.Authorization/roleAssignments"]
    assert role["scope"] == "[resourceId('Microsoft.Storage/storageAccounts', variables('storageAccountName'))]"
    assert role["properties"]["roleDefinitionId"] == "[variables('blobOwnerRoleId')]"
    assert "b7e6dc6d-f1e8-4753-8033-0f276bb0955b" in variables["blobOwnerRoleId"]
    assert "variables('functionAppName')" in role["properties"]["principalId"] and ".identity.principalId" in role["properties"]["principalId"]

    site = props["siteConfig"]
    assert "alwaysOn" not in site and "linuxFxVersion" not in site
    settings = site["appSettings"]
    for prohibited in ("WEBSITE_CONTENT", "WEBSITE_RUN_FROM_PACKAGE", "FUNCTIONS_WORKER_RUNTIME", "FUNCTIONS_EXTENSION_VERSION", "listKeys"):
        assert prohibited not in settings, prohibited
    base, gate, telemetry = settings.partition("if(parameters('enableMonitoring'), ")
    assert gate and "APPLICATIONINSIGHTS" not in base
    assert "'AzureWebJobsStorage__accountName', 'value', variables('storageAccountName')" in base
    assert "'AzureWebJobsStorage__credential', 'value', 'managedidentity'" in base
    assert "'APPLICATIONINSIGHTS_CONNECTION_STRING'" in telemetry and ".ConnectionString" in telemetry
    assert telemetry.endswith(", createArray()))]"), "Monitoring off must contribute no telemetry settings"

    monitoring = {"Microsoft.Insights/components", "Microsoft.OperationalInsights/workspaces", APIM + "/loggers"}
    assert {r["type"] for r in resources.values() if r.get("condition") == MONITOR} == monitoring
    for kind in ("Microsoft.Web/sites", container_type, "Microsoft.Authorization/roleAssignments", APIM):
        assert "condition" not in resources[kind], kind
    for key in ("applicationInsightsName", "applicationInsightsInstrumentationKey", "applicationInsightsConnectionString"):
        expression = template["outputs"][key]["value"]
        assert expression.startswith("[if(parameters('enableMonitoring'),") and expression.endswith(", '')]")
    assert resources["Microsoft.Insights/components"]["properties"]["WorkspaceResourceId"].startswith("[resourceId('Microsoft.OperationalInsights/workspaces'")
    assert resources["Microsoft.OperationalInsights/workspaces"]["properties"]["retentionInDays"] == "[parameters('logRetentionDays')]"
    assert params["enableCosmosDb"]["defaultValue"] is False
    for name, resource in resources.items():
        if name.startswith("Microsoft.DocumentDB/"):
            assert resource["condition"] == "[parameters('enableCosmosDb')]", name

    routing = ["/apis", "/apis/operations", "/apis/policies", "/namedValues", "/backends"]
    assert params["configureApiBackend"]["defaultValue"] is True
    assert {r["type"] for r in resources.values() if r.get("condition") == ROUTING} == {APIM + part for part in routing}
    named = resources[APIM + "/namedValues"]
    assert named["properties"]["secret"] is True and named["properties"]["displayName"] == "function-key"
    secret = named["properties"]["value"]
    assert "listKeys(" in secret and "/host/default" in secret and secret.endswith(".functionKeys.default]")
    assert any("Microsoft.Authorization/roleAssignments" in dep for dep in named["dependsOn"])
    backend = resources[APIM + "/backends"]
    assert "function-key" in backend["properties"]["credentials"]["header"]["x-functions-key"][0]
    assert any(APIM + "/namedValues" in dep for dep in backend["dependsOn"])
    assert "variables('functionAppName')" in backend["properties"]["url"]
    ops = resources[APIM + "/apis/operations"]
    assert "length(variables('operations'))" in ops["copy"]["count"]
    assert ops["properties"]["method"].endswith("[copyIndex()].method]") and ops["properties"]["urlTemplate"].endswith("[copyIndex()].path]")
    assert "'{id}'" in ops["properties"]["templateParameters"] and "'name', 'id'" in ops["properties"]["templateParameters"]
    assert {(o["method"], o["path"]) for o in variables["operations"]} == {
        ("GET", "/items"), ("GET", "/items/{id}"), ("POST", "/items"), ("PUT", "/items/{id}"),
        ("DELETE", "/items/{id}"), ("GET", "/health"),
    }

    policy = resources[APIM + "/apis/policies"]
    assert any(APIM + "/backends" in dep for dep in policy["dependsOn"])
    expression = policy["properties"]["value"]
    assert "'functions-backend', parameters('apimRateLimitCalls'), parameters('apimRateLimitPeriod'), variables('corsPolicy')" in expression
    def compiled_text(expr):
        return variables[re.search(r"format\(variables\('([^']+)'\)", expr)[1]]
    policy_text = compiled_text(expression)
    cors = variables["corsPolicy"]
    assert "if(empty(parameters('corsAllowedOrigins')), '', " in cors
    elements = variables["originElements"]
    assert "map(parameters('corsAllowedOrigins')" in elements and all(entity in elements for entity in ("&amp;", "&lt;", "&gt;"))
    for origins in (["https://www.example.com", "https://api.example.com"], []):
        origin_xml = "".join(f"<origin>{escape(o)}</origin>" for o in origins)
        cors_xml = compiled_text(cors).format(origin_xml) if origins else ""
        inbound = ET.fromstring(policy_text.format("functions-backend", 75, 45, cors_xml)).find("inbound")
        assert inbound.find("rate-limit").attrib == {"calls": "75", "renewal-period": "45"}
        assert inbound.find("set-backend-service").get("backend-id") == "functions-backend"
        assert [o.text for o in inbound.findall("cors/allowed-origins/origin")] == origins


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        arm = Path(temp) / "template.json"
        subprocess.run([args.bicep, "build", str(ROOT / "main.bicep"), "--no-restore", "--outfile", str(arm)], check=True)
        verify(json.loads(arm.read_text(encoding="utf-8-sig")), json.loads((ROOT / "parameters.example.json").read_text()))
    print("Flex runtime, deployment identity, monitoring opt-out and staged API routing passed.")


if __name__ == "__main__":
    main()
