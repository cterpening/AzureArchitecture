"""Inspect DNS link targets inside the published module as well as the native assertions."""

import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def check_links(changes):
    resources = [row["change"]["after"] for row in changes if row["type"] == "azapi_resource"]
    zones = [r["name"] for r in resources if r["type"].split("@")[0] == "Microsoft.Network/privateDnsZones"]
    links = [r for r in resources if r["type"].split("@")[0] == "Microsoft.Network/privateDnsZones/virtualNetworkLinks"]
    vnets = {row["name"]: row["change"]["after"]["id"] for row in changes if row["type"] == "azurerm_virtual_network"}
    expected = {f"link-{side}-{zone.replace('.', '-')}": vnets[side] for side in ("hub", "spoke") for zone in zones}
    assert len(links) == len(expected), "Expected one hub and one spoke link per zone"
    for link in links:
        properties = link["body"]["properties"]
        assert properties["virtualNetwork"]["id"] == expected[link["name"]], link["name"]
        assert properties["registrationEnabled"] is False, link["name"]
    assert all(r["type"].split("@")[0] != "Microsoft.Resources/deployments" for r in resources), "Unexpected AVM telemetry"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--terraform", default="terraform")
    args = parser.parse_args()
    run = subprocess.run([args.terraform, "test", "-json", "-verbose"], cwd=ROOT,
                         stdout=subprocess.PIPE, encoding="utf-8")
    seen = set()
    for line in run.stdout.splitlines():
        event = json.loads(line)
        if event["type"] == "test_plan":
            check_links(event["test_plan"]["resource_changes"])
            seen.add(event["@testrun"])
        elif event["type"] == "diagnostic" and event["diagnostic"]["severity"] == "error":
            print(event["diagnostic"]["detail"])
    run.check_returncode()
    assert seen == {"default_zones_and_links", "custom_zone_without_workspace"}, seen
    print("Both mock plans passed. Checked both VNet targets and auto-registration on every DNS link.")


if __name__ == "__main__":
    main()
