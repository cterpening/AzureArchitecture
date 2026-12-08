"""Compile the App Service starter and guard its outbound integration contract."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def compile_json(binary, command, source, output):
    result = subprocess.run(
        [binary, command, str(source), "--no-restore", "--outfile", str(output)],
        capture_output=True, text=True,
    )
    require(result.returncode == 0 and "warning" not in result.stderr.casefold(),
            result.stderr or result.stdout or f"Bicep {command} failed")
    return json.loads(output.read_text(encoding="utf-8-sig"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="app-service-landing-zone-") as directory:
        tmp = Path(directory)
        template = compile_json(args.bicep, "build", root / "main.bicep", tmp / "main.json")
        sample = compile_json(args.bicep, "build-params", root / "main.bicepparam", tmp / "parameters.json")

    resources = {resource["type"]: resource for resource in template["resources"]}
    plan = resources["Microsoft.Web/serverfarms"]
    site = resources["Microsoft.Web/sites"]
    insights = resources["Microsoft.Insights/components"]
    workspace = resources["Microsoft.OperationalInsights/workspaces"]
    network = resources["Microsoft.Network/virtualNetworks"]
    subnets = network["properties"]["subnets"]
    delegated = [subnet for subnet in subnets if subnet["name"] == "snet-app"]
    require(len(delegated) == 1, "Expected the application integration subnet")
    require(any(item["properties"]["serviceName"] == "Microsoft.Web/serverFarms"
                for item in delegated[0]["properties"]["delegations"]),
            "The integration subnet must be delegated to App Service")
    require(sample["parameters"]["projectName"]["value"] == "appzone"
            and sample["parameters"]["appServiceSku"]["value"] == "P2v3",
            "The sample must select P2v3 for appzone")
    require(template["parameters"]["appServiceSku"]["defaultValue"] == "P1v3"
            and plan["sku"]["name"] == "[parameters('appServiceSku')]",
            "The plan must take its SKU from appServiceSku, which defaults to P1v3")
    plan_id = site["properties"]["serverFarmId"]
    require("resourceId('Microsoft.Web/serverfarms'," in plan_id and plan_id in site["dependsOn"],
            "The app must use and depend on the selected App Service plan")
    require(plan["properties"]["reserved"] is True and site["properties"]["httpsOnly"] is True,
            "Expected a Linux plan and HTTPS-only site")
    stack, _, version = site["properties"]["siteConfig"]["linuxFxVersion"].partition("|")
    require(stack.upper() == "NODE" and version == "24-lts", "The Linux web app must run Node.js 24 LTS")
    require(site["identity"]["type"] == "UserAssigned"
            and any("Microsoft.ManagedIdentity/userAssignedIdentities" in dependency
                    for dependency in site["dependsOn"]),
            "The site must depend on its user-assigned identity")
    require("/subnets/snet-app" in site["properties"]["virtualNetworkSubnetId"]
            and any("Microsoft.Network/virtualNetworks" in dependency for dependency in site["dependsOn"]),
            "The site must integrate with the delegated VNet")
    workspace_id = insights["properties"]["WorkspaceResourceId"]
    require("condition" not in workspace and "condition" not in insights
            and "resourceId('Microsoft.OperationalInsights/workspaces'," in workspace_id
            and workspace_id in insights["dependsOn"],
            "Application Insights must link to and depend on the always-provisioned workspace")
    print("App Service Landing Zone Bicep checks passed for Node.js 24, both plan SKUs, "
          "HTTPS, identity, outbound VNet integration, and monitoring.")


if __name__ == "__main__":
    main()
