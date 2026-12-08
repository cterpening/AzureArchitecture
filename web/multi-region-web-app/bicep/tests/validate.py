"""Compile and check the supported resource-group template without Azure access."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def verify(template, sample):
    resources = {item["type"].lower(): item for item in template["resources"]}
    params = template["parameters"]
    runtime_param = params["dotnetVersion"]
    assert runtime_param["defaultValue"] == "10.0", "The template must default to .NET 10"
    assert sample["parameters"]["dotnetVersion"]["value"] == "10.0", "The sample must use .NET 10"
    if "allowedValues" in runtime_param:
        assert {"8.0", "10.0"} <= set(runtime_param["allowedValues"]), "Expected both runtime selections"
    assert params["healthCheckPath"]["defaultValue"] == "/health"
    assert params["enableStagingSlot"]["defaultValue"] is True
    profile = resources["microsoft.network/trafficmanagerprofiles"]
    assert profile["location"] == "global"
    assert profile["properties"]["trafficRoutingMethod"] == "Priority"
    probe = profile["properties"]["monitorConfig"]
    assert probe["protocol"] == "HTTPS" and probe["port"] == 443
    assert probe["path"] == "[parameters('healthCheckPath')]"
    assert len(template["variables"]["regions"]) == 2
    assert [(x["role"], x["priority"]) for x in template["variables"]["regions"]] == [
        ("primary", 1), ("secondary", 2)
    ]
    endpoint = resources["microsoft.network/trafficmanagerprofiles/azureendpoints"]
    assert "copy" in endpoint and "dependsOn" in endpoint
    assert "Microsoft.Web/sites" in endpoint["properties"]["targetResourceId"]
    assert "priority" in endpoint["properties"]["priority"]
    assert endpoint["properties"]["endpointStatus"] == "Enabled"
    web = resources["microsoft.web/sites"]
    assert "copy" in web and web["properties"]["httpsOnly"] is True
    assert web["properties"]["siteConfig"]["healthCheckPath"] == probe["path"]
    assert web["identity"]["type"] == "SystemAssigned"
    slot = resources["microsoft.web/sites/slots"]
    assert slot["condition"] == "[parameters('enableStagingSlot')]"
    assert slot["properties"]["httpsOnly"] is True
    for resource in (web, slot):
        assert resource["copy"]["count"] == "[length(variables('regions'))]"
        runtime = resource["properties"]["siteConfig"]["linuxFxVersion"]
        assert runtime == "[format('DOTNETCORE|{0}', parameters('dotnetVersion'))]", (
            f"{resource['type']} must use the selected .NET runtime in both regions"
        )
    web_name = web["name"][1:-1]
    assert f"[resourceId('Microsoft.Web/sites', {web_name})]" in slot["dependsOn"], (
        "Each staging slot must depend on its regional app"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(__file__).resolve().parents[1] / "main.bicep"
        output = Path(tmp) / "template.json"
        subprocess.run(
            [args.bicep, "build", str(source), "--no-restore", "--outfile", str(output)],
            check=True,
        )
        sample = json.loads(source.with_name("parameters.example.json").read_text(encoding="utf-8-sig"))
        verify(json.loads(output.read_text(encoding="utf-8-sig")), sample)
    print("Bicep multi-region routing, staging slot and .NET runtime checks passed.")


if __name__ == "__main__":
    main()
