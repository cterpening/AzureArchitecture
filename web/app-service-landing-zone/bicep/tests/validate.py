"""Compile the App Service starter and guard its outbound integration contract."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix="app-service-landing-zone-") as directory:
        output = Path(directory) / "main.json"
        result = subprocess.run(
            [args.bicep, "build", str(root / "main.bicep"), "--no-restore", "--outfile", str(output)],
            capture_output=True, text=True,
        )
        require(result.returncode == 0 and "warning" not in result.stderr.casefold(),
                result.stderr or result.stdout or "Bicep build failed")
        template = json.loads(output.read_text(encoding="utf-8-sig"))

    resources = {resource["type"]: resource for resource in template["resources"]}
    plan = resources["Microsoft.Web/serverfarms"]
    site = resources["Microsoft.Web/sites"]
    network = resources["Microsoft.Network/virtualNetworks"]
    subnets = network["properties"]["subnets"]
    delegated = [subnet for subnet in subnets if subnet["name"] == "snet-app"]
    require(len(delegated) == 1, "Expected the application integration subnet")
    require(any(item["properties"]["serviceName"] == "Microsoft.Web/serverFarms"
                for item in delegated[0]["properties"]["delegations"]),
            "The integration subnet must be delegated to App Service")
    require(template["parameters"]["appServiceSku"]["defaultValue"] == "P1v3"
            and plan["sku"]["name"] == "[parameters('appServiceSku')]",
            "Linux App Service must use the selected SKU")
    require(plan["properties"]["reserved"] is True and site["properties"]["httpsOnly"] is True,
            "Expected a Linux plan and HTTPS-only site")
    require(site["identity"]["type"] == "UserAssigned"
            and any("Microsoft.ManagedIdentity/userAssignedIdentities" in dependency
                    for dependency in site["dependsOn"]),
            "The site must depend on its user-assigned identity")
    require("/subnets/snet-app" in site["properties"]["virtualNetworkSubnetId"]
            and any("Microsoft.Network/virtualNetworks" in dependency for dependency in site["dependsOn"]),
            "The site must integrate with the delegated VNet")
    print("App Service Landing Zone Bicep checks passed: HTTPS, identity and outbound integration.")


if __name__ == "__main__":
    main()
