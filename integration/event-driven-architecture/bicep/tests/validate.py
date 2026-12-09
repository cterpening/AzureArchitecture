"""Check independent Flex workers and the post-publish archive subscription."""
import argparse
import json
from pathlib import Path
import subprocess


def check(template):
    resources = template["resources"]
    apps = [resource for resource in resources if resource["type"] == "Microsoft.Web/sites"]
    assert template["variables"]["processorNames"] == ["eg", "sb"]
    assert template["parameters"]["functionPlanSku"]["allowedValues"] == ["FC1"]
    assert template["parameters"]["configureArchiveSubscription"]["defaultValue"] is False
    plans = next(resource for resource in resources if resource["type"] == "Microsoft.Web/serverfarms")
    assert plans["copy"]["count"] == "[length(variables('processorNames'))]" and plans["sku"]["tier"] == "FlexConsumption"
    packages = next(resource for resource in resources if resource.get("copy", {}).get("name") == "releases")
    assert packages["properties"]["publicAccess"] == "None" and packages["copy"]["count"] == plans["copy"]["count"]
    assert len(apps) == 2
    for index, app in enumerate(apps):
        props = app["properties"]
        hosting = props["functionAppConfig"]
        marker = f"variables('processorNames')[{index}]"
        assert marker in props["serverFarmId"] and marker in hosting["deployment"]["storage"]["value"]
        assert hosting["runtime"] == {"name": "dotnet-isolated", "version": "11.0"}
        assert hosting["deployment"]["storage"]["authentication"]["type"] == "SystemAssignedIdentity"
        assert props["httpsOnly"] and app["identity"]["type"] == "SystemAssigned"
    grants = [resource for resource in resources if resource["type"] == "Microsoft.Authorization/roleAssignments"
              and "b7e6dc6d-f1e8-4753-8033-0f276bb0955b" in resource["properties"]["roleDefinitionId"]]
    assert len(grants) == 2 and len({grant["properties"]["principalId"] for grant in grants}) == 2
    archive = next(resource for resource in resources if resource["name"] == "archive-subscription")
    assert archive["condition"] == "[and(parameters('enableEventArchive'), parameters('configureArchiveSubscription'))]"
    assert archive["properties"]["eventDeliverySchema"] == "CloudEventSchemaV1_0"
    assert "/functions/ArchiveEvent" in archive["properties"]["destination"]["properties"]["resourceId"]
    settings = {item["name"] for item in apps[1]["properties"]["siteConfig"]["appSettings"]}
    assert {"OrderTopic", "OrderSubscription", "EventTopic", "EventSubscription"} <= settings


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    path = Path(__file__).resolve().parents[1] / "main.bicep"
    template = json.loads(subprocess.check_output([args.bicep, "build", str(path), "--no-restore", "--stdout"], encoding="utf-8"))
    check(template)
    print("Independent Flex hosts, identity storage, configured triggers and staged routing passed.")
