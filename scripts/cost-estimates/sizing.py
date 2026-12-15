"""Create a separate usage scenario from a published architecture inventory."""

import argparse
import csv
from decimal import ROUND_CEILING
from decimal import Decimal as D
from pathlib import Path

FACTORS = {"S": D("0.25"), "M": D("1"), "L": D("4"), "XL": D("10")}
# The import has no quota field. test_charge_guard checks each of these
# single-share accounts against the parent reference and quota in Terraform.
FILE_SHARE_QUOTAS_GIB = {
    "storage/azure-file-sync/azurerm_storage_account.main": 50,
    "compute/azure-virtual-desktop/azurerm_storage_account.main": 100,
}
USAGE = {
    "Networking_VirtualNetwork": (
        "IngressGB",
        "EgressGB",
        "PrivateLinkProcessedIngressGB",
        "PrivateLinkProcessedEgressGB",
    ),
    "Mgmt_LogAnalytics": ("IngestedGB",),
    "Security_Sentinel": ("IngestedGB",),
    "Security_KeyVault": ("SecretOperations",),
    "Storage_Accounts": ("CapacityGB", "Transactions10K"),
    "DB_CosmosDB": ("ServerlessRUsMillions", "StorageGB"),
    "AI_Language": ("TextRecords",),
    "AI_Vision": ("ImageTransactions",),
    "Analytics_Databricks": ("HoursPerMonth",),
    "Networking_AzureDnsPrivateZones": ("MonthlyQueries",),
    "DevOps_LoadTesting": ("VirtualUserHours",),
    "Mgmt_Grafana": ("GrafanaUsers",),
    "Mgmt_Prometheus": ("MetricSamplesIngestedMillions",),
    "Mgmt_Automation": ("JobRuntimeMinutes",),
    "Networking_FrontDoor": ("Requests10K", "DataTransferInGB", "DataTransferOutGB"),
    "IoT_IoTHubDeviceProvisioningService": ("ProvisioningOperations1K",),
    "Web_ApiManagement": ("MonthlyApiOperations",),
    "IoT_EventGrid": ("Operations100K",),
    "Analytics_DataShare": ("DatasetSnapshots",),
    "Networking_AppGatewayForContainers": ("CapacityUnitHours",),
    "Storage_AzureFileSync": ("RegisteredServerCount",),
    "Containers_ACI": ("VcpuHours", "MemoryGBHours"),
    "Web_SignalR": ("MessagesMillions",),
    **{
        "Starter_" + name: ("Quantity",)
        for name in (
            "GPT4oInput",
            "GPT4oOutput",
            "MiniInput",
            "MiniOutput",
            "Embedding",
            "AzureActivities",
            "AzureCopy",
            "QueuePuts",
            "JobCPU",
            "JobMemory",
            "LakeHotLRS",
        )
    },
}


def usage_fields(row):
    """Allow only marked starter examples, including the independently published pilot."""
    service = row["ServiceId"]
    note = row["Notes"]
    if note.startswith("Scenario "):
        raise ValueError("Start from the original inventory for each size.")
    if not note.startswith("Example. "):
        pilot = (service, row.get("ResourceId"), row.get("ScenarioName"))
        if (
            pilot
            not in {
                ("Web_SignalR", "azurerm_signalr_service.main", "SignalR dev - Standard S1"),
                (
                    "Mgmt_LogAnalytics",
                    "azurerm_log_analytics_workspace.main[0]",
                    "SignalR dev - shared telemetry",
                ),
            }
            or "Example only -" not in note
        ):
            return ()
    if service == "Containers_ACI" and "runtime of 1 total group-hours." not in note:
        # Continuous container groups already use the full month.
        return ()
    if service not in USAGE:
        raise ValueError(f"Review usage fields for {service} before scaling.")
    fields = []
    for name in USAGE[service]:
        if row.get(name) in (None, ""):
            continue
        value = D(str(row[name]))
        if not value.is_finite() or value < 0:
            raise ValueError(f"Invalid {service} {name}")
        if value:
            fields.append(name)
    if not fields:
        raise ValueError(f"Missing positive example inputs for {service}")
    return tuple(fields)


def resized(row, size):
    factor = FACTORS[size]
    fields = usage_fields(row)
    copy = dict(row)
    if not fields or size == "M":
        return copy
    cap = ""
    for name in fields:
        amount = D(str(row[name])) * factor
        if name in {"RegisteredServerCount", "GrafanaUsers"}:
            amount = amount.to_integral_value(rounding=ROUND_CEILING)
        if name == "CapacityGB" and row.get("AccountKind") == "FileStorage":
            quota = FILE_SHARE_QUOTAS_GIB.get(row.get("ResourceId"))
            if quota is not None and amount > quota:
                amount = D(quota)
                cap = f" Stored data is capped at the {quota} GiB share quota. Writes still scale."
        copy[name] = format(amount.normalize(), "f")
    copy["Notes"] = (
        f"Scenario {size}. Example usage at {factor}x the original monthly basis for "
        + ", ".join(fields)
        + f".{cap} Verify quantities, capacity and shared allowances before budgeting."
    )
    return copy


def create(source, output, size):
    with source.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        header = reader.fieldnames
        required = {"ServiceId", "ResourceId", "ScenarioName", "Currency", "Notes"}
        if not header or len(set(header)) != len(header) or not required.issubset(header):
            raise ValueError("Expected a published inventory with unique column names.")
        rows = list(reader)
    if not rows or len({r["ResourceId"] for r in rows}) != len(rows):
        raise ValueError("Supply a nonempty inventory with unique resource IDs.")
    if any(None in r or None in r.values() or r["Currency"] != "USD" for r in rows):
        raise ValueError("Use a well-formed USD inventory.")
    updated = [resized(r, size) for r in rows]
    with output.open("x", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=header, lineterminator="\n")
        writer.writeheader()
        writer.writerows(updated)
    return sum(a != b for a, b in zip(rows, updated, strict=True))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory", type=Path)
    parser.add_argument("--size", required=True, choices=FACTORS)
    parser.add_argument("-o", "--output", required=True, type=Path)
    args = parser.parse_args()
    changed = create(args.inventory, args.output, args.size)
    print(f"Changed {changed} usage rows. Check the case's unpriced items separately.")
