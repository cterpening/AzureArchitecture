"""Price three Azure sandbox mock-plan configurations offline, separately from the default."""

import argparse
import json
import re
from collections import Counter
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import batch
import hcl2
import independent_prices
import inventory
import sizing

CASE = "governance/azure-sandbox"
FOLDER = CASE + "/terraform"
FIXTURE = FOLDER + "/tests/sandbox.tftest.hcl"
RATES = Path(__file__).with_name("optional-rates.csv")
SNAPSHOT = "2026-12-13"
BASE = {"application_network", "bastion"}
PROFILES = {
    "staged_management": BASE,
    "private_jump": BASE | {"linux_jumpbox"},
    "linux_workload": BASE | {"linux_jumpbox", "linux_workload"},
}
HOURS = 730


def _flags(profile):
    """Read only literal module switches. Never evaluate the SSH key expression."""
    if profile not in PROFILES:
        raise ValueError("Choose a reviewed sandbox profile")
    fixture = hcl2.loads((inventory.ROOT / FIXTURE).read_text(encoding="utf-8-sig"))
    (run,) = [block[profile] for block in fixture["run"] if profile in block]
    (inputs,) = run["variables"]
    if (
        fixture.get("variables")
        or run.get("command") != "${plan}"
        or run.get("expect_failures")
        or set(inputs) != {"modules"}
    ):
        raise ValueError(f"Review changed test inputs for {profile}")
    modules = inputs["modules"]
    flags = {k: v for k, v in modules.items() if k not in {"ssh_public_key", "operator_group_id"}}
    if set(flags) != PROFILES[profile] or any(value is not True for value in flags.values()):
        raise ValueError(f"Review changed module switches for {profile}")
    return flags


def _resources(profile):
    files = inventory.parse(FOLDER)
    (modules,) = [
        b["modules"] for doc in files.values() for b in doc.get("variable", []) if "modules" in b
    ]
    if modules["default"] != {}:
        raise ValueError("Check for overlap with resources now enabled in the sandbox default")
    modules["default"] = _flags(profile)
    resources, gaps, regions, _ = inventory.extract(CASE, FOLDER, files)
    # Reader assignments have no separate usage meter. No other unresolved iterations are safe.
    if regions != ["eastus2"] or any(g[0] != "azurerm_role_assignment.operator" for g in gaps):
        raise ValueError("Review the sandbox region and unresolved Terraform resources")
    (host,) = [r for r in resources if r["type"] == "azurerm_bastion_host"]
    attrs = host["attrs"]
    if (host["count"], attrs.get("sku"), attrs.get("scale_units", 2)) != (
        1,
        "Standard",
        2,
    ):
        raise ValueError("Expected one Standard Bastion with two included instances")

    records = []
    for resource in resources:
        rows, _ = batch.mapping(resource, resources)
        for service, values, basis, note in rows:
            if resource["count"] != 1:
                raise ValueError(f"Review the count for {resource['address']}")
            row = dict(
                ServiceId=service,
                Region=resource["region"],
                Currency="USD",
                Notes=basis.title() + ". " + note,
                **values,
            )
            records.append((resource["address"], basis, row))
    expected = Counter(Mgmt_LogAnalytics=1, Networking_VirtualNetwork=2, Starter_PublicIPv4=1)
    if profile != "staged_management":
        expected["Compute_VM"] = 1
    if profile == "linux_workload":
        expected.update(("Starter_PublicIPv4", "Starter_NatGateway", "Starter_DiskP4LRS"))
    if Counter(row["ServiceId"] for _, _, row in records) != expected:
        raise ValueError(f"Review changed resource counts or charges for {profile}")
    return host, records


def _bastion(catalog):
    # The published default has no Standard Bastion, so this meter lives in optional-rates.csv.
    (rate,) = [
        r
        for r in catalog.rates["eastus2", "Standard Gateway", "1 Hour"]
        if r["productName"] == "Azure Bastion"
        and r["skuName"] == "Standard"
        and r["effectiveStartDate"][:10] <= SNAPSHOT < (r["effectiveEndDate"] or "9999")[:10]
    ]
    if rate["tierMinimumUnits"] != 0 or rate["unitPrice"] <= 0:
        raise ValueError("Check the Standard Bastion rate")
    return independent_prices.Charge(
        "eastus2",
        rate["meterName"],
        "1 Hour",
        ((Decimal(HOURS), rate["unitPrice"]),),
        rate["meterId"],
    )


def estimate(profile, size="M", vm_hours=None):
    """Keep allocated infrastructure fixed when only VM billable hours change."""
    if size not in sizing.FACTORS:
        raise ValueError("Select S, M, L or XL for the usage examples")
    if vm_hours is not None:
        if profile == "staged_management":
            raise ValueError("This profile has no VM")
        if (
            not re.fullmatch(r"[0-9]{1,3}(?:\.[0-9]{1,9})?", str(vm_hours))
            or Decimal(str(vm_hours)) > HOURS
        ):
            raise ValueError("VM billable hours must be between 0 and 730")
    host, records = _resources(profile)
    catalog = independent_prices.Catalog(supplemental=RATES)
    items = []
    hours = None

    def item(address, basis, charges):
        items.append(
            {
                "resource": address,
                "basis": basis,
                "meters": [
                    {
                        "id": c.meter_id,
                        "name": c.meter,
                        "unit": c.unit,
                        "quantityAndUSDPerUnit": c.bands,
                    }
                    for c in charges
                ],
                "monthlyUSD": sum((c.monthly for c in charges), Decimal(0)),
            }
        )

    item(host["address"], "capacity", [_bastion(catalog)])
    for address, basis, data in records:
        row = sizing.resized(data, size)
        if row["ServiceId"] == "Compute_VM":
            if (row["OperatingSystem"], row["SkuOrTier"]) != (
                "Linux",
                "Standard_D2s_v5",
            ):
                raise ValueError("Review the sandbox Linux VM SKU")
            hours = Decimal(HOURS) if vm_hours is None else Decimal(str(vm_hours))
            row["HoursPerMonth"] = hours
        item(address, basis, catalog.charges(row))

    total = sum(i["monthlyUSD"] for i in items)
    return {
        "testSource": FIXTURE,
        "snapshot": SNAPSHOT,
        "profile": profile,
        "region": "eastus2",
        "size": size,
        "bastionScaleUnits": host["attrs"].get("scale_units", 2),
        "vmBillableHours": hours,
        "allocatedMonthlyUSD": sum(i["monthlyUSD"] for i in items if i["basis"] == "capacity"),
        "partialMonthlyUSD": total,
        "roundedMonthlyUSD": total.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP),
        "items": items,
        "excludes": "OS disk, NAT processing, other transfer, extra logs, backup and disk extras.",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", choices=PROFILES)
    parser.add_argument("--size", choices=sizing.FACTORS, default="M", help="Log and peering usage")
    parser.add_argument("--vm-hours", help="Billable hours for the jump VM in a 730-hour month")
    args = parser.parse_args()
    try:
        result = estimate(args.profile, args.size, args.vm_hours)
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, default=str, indent=2))
