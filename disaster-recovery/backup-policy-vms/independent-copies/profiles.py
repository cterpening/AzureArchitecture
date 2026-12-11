"""Render the independently deployed regional vault profiles from one reviewed topology."""

import argparse
import json
from pathlib import Path
import re
import subprocess
from uuid import UUID


def render(topology):
    regions = topology["regions"]
    if set(regions) != {"primary", "secondary"}:
        raise ValueError("Specify primary and secondary regions")
    vault_subscriptions = {UUID(r["subscription"]) for r in regions.values()}
    groups = {UUID(r["operatorGroup"]) for r in regions.values()}
    locations = {r["location"].lower() for r in regions.values()}
    if any(len(values) != 2 for values in (vault_subscriptions, groups, locations)):
        raise ValueError(
            "Each copy needs its own vault subscription, operator group and region"
        )
    output = {}
    guards = set()
    for role, profile in regions.items():
        location = profile["location"].lower()
        guard_id = profile["guardId"]
        guard = re.fullmatch(
            r"/subscriptions/([^/]+)/resourceGroups/([^/]+)/providers/Microsoft\.DataProtection/resourceGuards/([^/]+)",
            guard_id,
            re.I,
        )
        if (
            not guard
            or UUID(guard[1]) in vault_subscriptions
            or guard_id.lower() in guards
        ):
            raise ValueError(
                "Choose a separate regional Resource Guard in a security subscription"
            )
        guards.add(guard_id.lower())
        if not re.fullmatch(r"[a-z][a-z0-9]+", location):
            raise ValueError("Use the Azure region name without spaces")
        vm_group, vm_name = (profile[k] for k in ("vmGroup", "vmName"))
        if not all(re.fullmatch(r"[\w().-]+", value) for value in (vm_group, vm_name)):
            raise ValueError("Use VM and resource-group names, without an ARM path")
        sub = str(UUID(profile["subscription"]))
        lock = profile.get("lockAfterTest", False)
        if type(lock) is not bool:
            raise ValueError("lockAfterTest is a JSON boolean")
        operator = str(UUID(profile["operatorGroup"]))
        vm_id = f"/subscriptions/{sub}/resourceGroups/{vm_group}/providers/Microsoft.Compute/virtualMachines/{vm_name}"
        common = {
            "environment": role,
            "location": location,
            "workload": "copy",
            "owner": topology["owner"],
        }
        output[role] = {
            "terraform": {
                **common,
                "vm_ids": [vm_id],
                "retention_daily_count": 30,
                "independent_copy": {
                    "guard_id": guard_id,
                    "operator_group": operator,
                    "lock_after_test": lock,
                },
            },
            "bicep": {
                **common,
                "protectedVms": [{"resourceGroup": vm_group, "name": vm_name}],
                "dailyRetention": 30,
                "independentCopy": {
                    "guardId": guard_id,
                    "operatorGroup": operator,
                    "lockAfterTest": lock,
                },
            },
        }
    return output


def check_azure(topology, profiles):
    for role, inputs in profiles.items():
        region = topology["regions"][role]["location"].lower()
        terraform = inputs["terraform"]
        guard_id = terraform["independent_copy"]["guard_id"]
        for arm_id in [terraform["vm_ids"][0], guard_id]:
            result = subprocess.check_output(
                ["az", "resource", "show", "--ids", arm_id, "--output", "json"],
                text=True,
            )
            resource = json.loads(result)
            if (
                resource["id"].lower() != arm_id.lower()
                or resource["location"].lower() != region
            ):
                raise ValueError(
                    f"{role} resource {arm_id} must be located in {region}"
                )
            if (
                arm_id == guard_id
                and resource["properties"].get("vaultCriticalOperationExclusionList")
                != []
            ):
                raise ValueError(
                    f"{role} guard must return an empty critical-operation exclusion list"
                )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("topology", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument(
        "--check-azure",
        action="store_true",
        help="Read the real staging VMs and guards using Azure CLI",
    )
    args = parser.parse_args()
    topology = json.loads(args.topology.read_text(encoding="utf-8-sig"))
    profiles = render(topology)
    if args.check_azure:
        check_azure(topology, profiles)
    args.output.mkdir(parents=True, exist_ok=True)
    for role, inputs in profiles.items():
        parameters = {
            "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#",
            "contentVersion": "1.0.0.0",
            "parameters": {k: {"value": v} for k, v in inputs["bicep"].items()},
        }
        for filename, content in [
            (f"{role}.tfvars.json", inputs["terraform"]),
            (f"{role}.parameters.json", parameters),
        ]:
            (args.output / filename).write_text(
                json.dumps(content, indent=2) + "\n", encoding="utf-8"
            )


if __name__ == "__main__":
    main()
