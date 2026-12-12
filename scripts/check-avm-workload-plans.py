"""Check workload settings that published AVM Terraform modules do not export.

From an initialized variant, pipe terraform test -json -verbose into this
script. The checker reads the native test plan in memory and prints only the
scenario and number of checked workload resources.
"""

import json
import sys


CHECKED_ROOTS = {
    "compute/aks-baseline/AVM_Terraform",
    "compute/aks-dapr-microservices/AVM_Terraform",
    "compute/aks-keda-autoscaling/AVM_Terraform",
    "compute/aks-microservices-service-mesh/AVM_Terraform",
    "compute/aks-secure-baseline-pci/AVM_Terraform",
    "compute/aks-workload-identity/AVM_Terraform",
    "compute/azure-digital-twins/AVM_Terraform",
    "compute/azure-red-hat-openshift/AVM_Terraform",
    "data/data-lake-with-azure-data-lake-storage/AVM_Terraform",
    "data/event-hubs-capture/AVM_Terraform",
    "data/event-hubs-kafka/AVM_Terraform",
    "data/fabric-real-time-analytics/AVM_Terraform",
    "data/real-time-analytics-stream-analytics/AVM_Terraform",
    "data/stream-analytics-powerbi/AVM_Terraform",
}


def check_workload(plan, scenario):
    count = 0
    for change in plan["resource_changes"]:
        address = change["address"]
        if not address.startswith("module.") or change["mode"] != "managed":
            continue
        resource = change["change"]["after"] or {}
        body = resource.get("body") or {}
        properties = body.get("properties") or {}
        resource_type = (resource.get("type") or "").split("@")[0].lower()
        if change["type"] == "azurerm_eventhub_namespace":
            valid = (
                resource["sku"] == "Standard"
                and resource["capacity"] >= 1
                and resource["local_authentication_enabled"]
                and resource["public_network_access_enabled"]
            )
        elif change["type"] == "azapi_update_resource" and resource_type == "microsoft.storage/storageaccounts/blobservices":
            valid = (
                properties.get("isVersioningEnabled") is False
                and all(
                    properties.get(policy, {}).get("enabled") is True and properties[policy].get("days") == 7
                    for policy in ("deleteRetentionPolicy", "containerDeleteRetentionPolicy")
                )
            )
        elif change["type"] == "azapi_resource" and resource_type == "microsoft.containerservice/managedclusters":
            system_pool = properties["agentPoolProfiles"][0]
            oms_agent = properties["addonProfiles"].get("omsagent") or {}
            valid = (
                system_pool["mode"] == "System"
                and bool(system_pool["vmSize"])
                and properties["enableRBAC"]
                and bool(oms_agent.get("enabled")) == (scenario == "default_workload")
            )
        elif change["type"] == "azapi_resource" and resource_type == "microsoft.redhatopenshift/openshiftclusters":
            valid = (
                properties["apiserverProfile"]["visibility"] == "Public"
                and properties["ingressProfiles"][0]["visibility"] == "Public"
                and properties["workerProfiles"][0]["count"] >= 3
            )
        else:
            continue
        if not valid:
            raise ValueError(f"{scenario}: workload configuration differs at {address}")
        count += 1
    if count == 0:
        raise ValueError(f"{scenario}: no supported primary workload in the plan")
    return count


def main(stream):
    required = {"default_workload", "monitoring_disabled"}
    plans = {}
    summary = None
    for line in stream:
        message = json.loads(line.lstrip("\ufeff"))
        if message["type"] == "test_plan":
            scenario = message["@testrun"]
            # Extra runs have their own Terraform assertions and can exercise different monitoring policies.
            if scenario not in required:
                continue
            if scenario in plans:
                raise ValueError(f"{scenario}: duplicate plan")
            plans[scenario] = check_workload(message["test_plan"], scenario)
        elif message["type"] == "test_summary":
            summary = message["test_summary"]
    if set(plans) != required or not summary or summary["failed"] or summary["errored"] or summary["passed"] < len(required):
        raise ValueError("Both native plan runs must pass and emit their verbose plans")
    for scenario, count in plans.items():
        print(f"{scenario}: checked {count} workload resource(s)")


if __name__ == "__main__":
    try:
        main(sys.stdin)
    except (ValueError, KeyError, TypeError, IndexError) as error:
        sys.exit(str(error))
