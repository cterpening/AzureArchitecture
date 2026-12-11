"""Read policy state and both VNet peerings for the deployed workload through Azure CLI."""

import argparse
import json
from pathlib import Path
import re
import subprocess
from urllib.parse import urlencode, urlsplit

ARM = "https://management.azure.com"
LOCATIONS = "/providers/microsoft.authorization/policydefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"


def expect(condition, message):
    if not condition:
        raise ValueError(message)


def azure(*args):
    result = subprocess.run(
        ["az", *args, "--only-show-errors", "--output", "json"],
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip())
    return json.loads(result.stdout)


def pages(resource, version, query=None):
    url = ARM + resource + "?" + urlencode({"api-version": version, **(query or {})})
    records = []
    while url:
        parts = urlsplit(url)
        expect(
            parts.scheme == "https" and parts.netloc == "management.azure.com",
            "Unexpected ARM continuation URL",
        )
        result = azure("rest", "--method", "get", "--url", url)
        records.extend(result["value"])
        url = result.get("nextLink")
    return records


def verify(profile, platform, group, outward, inward, assignments, states):
    rg = f"/subscriptions/{profile['workloadSubscription']}/resourceGroups/{group}"
    network = (
        rg
        + "/providers/Microsoft.Network/virtualNetworks/"
        + profile["name"]
        + "-spoke"
    )
    for local, remote, rows in (
        (network, platform["hubId"], outward),
        (platform["hubId"], network, inward),
    ):
        matching = [
            r
            for r in rows
            if r["id"].lower().startswith(local.lower() + "/virtualnetworkpeerings/")
            and r["properties"]["remoteVirtualNetwork"]["id"].lower() == remote.lower()
        ]
        expect(
            len(matching) == 1, "Both subscriptions must peer to the exact remote VNet"
        )
        link = matching[0]["properties"]
        expect(
            link["peeringState"] == "Connected"
            and link["allowVirtualNetworkAccess"]
            and link["allowForwardedTraffic"],
            "The platform and workload peerings must be connected and permit forwarded traffic",
        )
    selected = [
        a
        for a in assignments
        if a["id"].lower() == platform["policyAssignmentId"].lower()
    ]
    expect(
        len(selected) == 1,
        "The expected regional policy assignment is missing from the resource group's effective scope",
    )
    policy = selected[0]["properties"]
    expect(
        policy.get("enforcementMode", "Default").lower() == "default"
        and policy["policyDefinitionId"].lower() == LOCATIONS,
        "An enforcing Allowed locations policy is required for this acceptance profile",
    )
    regions = policy["parameters"]["listOfAllowedLocations"]["value"]
    expect(
        profile["location"].lower() in [r.lower() for r in regions],
        "The policy excludes the workload region",
    )
    for scope in policy.get("notScopes", []):
        excluded = scope.lower().rstrip("/")
        expect(
            rg.lower() != excluded and not rg.lower().startswith(excluded + "/"),
            "The assignment excludes the workload group",
        )
    for tier in ("front", "api"):
        expected = (
            rg
            + "/providers/Microsoft.Compute/virtualMachineScaleSets/"
            + profile["name"]
            + "-"
            + tier
        )
        evaluated = [
            s["complianceState"]
            for s in states
            if s["resourceId"].lower() == expected.lower()
            and s["policyAssignmentId"].lower()
            == platform["policyAssignmentId"].lower()
        ]
        expect(
            bool(evaluated) and all(s == "Compliant" for s in evaluated),
            "Missing or noncompliant policy state for the " + tier + " tier",
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path)
    parser.add_argument("platform", type=Path)
    parser.add_argument("--resource-group", required=True)
    args = parser.parse_args()
    profile = json.loads(args.profile.read_text())
    platform = json.loads(args.platform.read_text())
    group = args.resource_group
    expect(bool(re.fullmatch(r"[\w.()-]+", group)), "Invalid workload resource group")
    rg = f"/subscriptions/{profile['workloadSubscription']}/resourceGroups/{group}"
    network = (
        rg
        + "/providers/Microsoft.Network/virtualNetworks/"
        + profile["name"]
        + "-spoke"
    )
    external = pages(platform["hubId"] + "/virtualNetworkPeerings", "2023-11-01")
    workload = pages(network + "/virtualNetworkPeerings", "2023-11-01")
    assignments = pages(
        rg + "/providers/Microsoft.Authorization/policyAssignments",
        "2026-06-01",
        {"$filter": "atScope()"},
    )
    target = platform["policyAssignmentId"]
    expect("'" not in target, "Invalid policy assignment ID")
    states = azure(
        "policy",
        "state",
        "list",
        "--subscription",
        profile["workloadSubscription"],
        "--resource-group",
        group,
        "--filter",
        "PolicyAssignmentId eq '" + target + "'",
    )
    verify(profile, platform, group, workload, external, assignments, states)
    print(
        "Both directions of peering and both scale sets' effective region-policy states verified."
    )


if __name__ == "__main__":
    main()
