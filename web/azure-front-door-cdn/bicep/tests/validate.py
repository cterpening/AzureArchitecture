"""Compile the Azure Front Door template and check its origin, route and deployment contract."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def verify(template):
    parameters = template["parameters"]
    variables = template["variables"]
    resources = {r["type"]: r for r in template["resources"]}
    assert set(parameters["originKind"]["allowedValues"]) == {"existing", "blob-website", "static-web-app-media"}
    assert parameters["originKind"]["defaultValue"] == "existing"
    assert parameters["existingOriginHostName"]["defaultValue"] == ""
    assert "empty(parameters('existingOriginHostName'))" in variables["createStorage"]
    assert "'existing'" in variables["createStorage"] and "not(" in variables["createStorage"]
    assert "variables('createStorage')" in variables["createApp"] and "'static-web-app-media'" in variables["createApp"]

    assert resources["Microsoft.Cdn/profiles"]["sku"]["name"] == "Standard_AzureFrontDoor"
    assert "Microsoft.Cdn/profiles/endpoints" not in resources
    assert not any("dns" in name.lower() or "customdomains" in name.lower() for name in resources)
    storage = resources["Microsoft.Storage/storageAccounts"]
    service = resources["Microsoft.Storage/storageAccounts/blobServices"]
    assert storage["condition"] == service["condition"] == "[variables('createStorage')]"
    for value in ("'blob-website'", "'staticWebsite'", "'enabled', true()", "'index.html'", "'404.html'"):
        assert value in service["properties"]
    media = resources["Microsoft.Storage/storageAccounts/blobServices/containers"]
    assert media["condition"] == resources["Microsoft.Web/staticSites"]["condition"] == "[variables('createApp')]"
    assert media["properties"]["publicAccess"] == "Blob" and "media" in media["name"]

    origin = resources["Microsoft.Cdn/profiles/originGroups/origins"]
    origin_props = origin["properties"]
    assert origin_props["hostName"] == origin_props["originHostHeader"]
    for value in ("existingOriginHostName", "primaryEndpoints.web", "primaryEndpoints.blob", "fail("):
        assert value in origin_props["hostName"]
    assert origin_props["enforceCertificateNameCheck"] and origin_props["httpsPort"] == 443
    assert any("storageAccounts/blobServices" in dep for dep in origin["dependsOn"])

    route = resources["Microsoft.Cdn/profiles/afdEndpoints/routes"]
    for value in ("'Http', 'Https'", "'HttpsOnly'", "'httpsRedirect', 'Enabled'", "'linkToDefaultDomain', 'Enabled'",
                  "'static-web-app-media'), '/media/*', '/*'", "'IgnoreQueryString', 'UseQueryString'"):
        assert value in route["properties"]
    assert any("originGroups/origins" in dep for dep in route["dependsOn"])
    diagnostic = resources["Microsoft.Insights/diagnosticSettings"]
    workspace = resources["Microsoft.OperationalInsights/workspaces"]
    assert diagnostic["condition"] == workspace["condition"] == "[parameters('enableMonitoring')]"
    assert workspace["properties"]["retentionInDays"] == "[parameters('logRetentionDays')]"
    assert diagnostic["properties"]["logs"] == [{"categoryGroup": "allLogs", "enabled": True}]
    assert diagnostic["properties"]["metrics"] == [{"category": "AllMetrics", "enabled": True}]
    assert set(template["outputs"]) == {"afdEndpointHostname", "originHostName", "storageAccountName", "staticWebAppHostname"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(__file__).resolve().parents[1] / "main.bicep"
        output = Path(tmp) / "template.json"
        subprocess.run([args.bicep, "build", str(source), "--no-restore", "--outfile", str(output)], check=True)
        verify(json.loads(output.read_text(encoding="utf-8-sig")))
    print("Front Door Standard Bicep origin, route and coexistence checks passed.")


if __name__ == "__main__":
    main()
