"""Price two East US 2 Consumption apps over 730 hours, excluding non-compute charges."""

import argparse
import csv
import json
from decimal import Decimal, InvalidOperation
from pathlib import Path

HERE = Path(__file__).resolve().parent
ACTIVE = HERE.parents[1] / "catalog" / "cost-rates.csv"
IDLE = HERE / "optional-rates.csv"
SNAPSHOT = "2026-12-13"
SECONDS = 730 * 3600
MAX_REPLICAS = 3
EXAMPLES = {
    "minimum-idle": (0, SECONDS),
    "minimum-active": (SECONDS, 0),
    "maximum-active": (MAX_REPLICAS * SECONDS, 0),
}
# One replica requests half a vCPU and 1 GiB. Grants are subscription-wide.
RESOURCES = {
    "vCPU": ("1 Second", Decimal("0.5"), 180_000),
    "Memory": ("1 GiB Second", Decimal(1), 360_000),
}


def _rate(path, meter, unit):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = [
            row
            for row in csv.DictReader(stream, strict=True)
            if row["meterName"] == meter and row["armRegionName"] == "eastus2"
        ]
    if len(rows) != 1:
        raise ValueError(f"Expected one East US 2 rate for {meter}.")
    row = rows[0]
    price = Decimal(row["unitPrice"])
    if not (
        row["productName"] == row["serviceName"] == "Azure Container Apps"
        and row["skuName"] == "Standard"
        and row["skuId"] == "DZH318Z0B0NC/0002"
        and row["unitOfMeasure"] == unit
        and row["currencyCode"] == "USD"
        and row["type"] == "Consumption"
        and row["meterId"]
        and Decimal(row["tierMinimumUnits"]) == 0
        and price.is_finite()
        and price > 0
        and row["effectiveStartDate"]
        and row["effectiveStartDate"][:10] <= SNAPSHOT < (row["effectiveEndDate"] or "9999")[:10]
    ):
        raise ValueError(f"Verify the {meter} schedule for {SNAPSHOT}.")
    return row["meterId"], price


def _validate(name, pair):
    if (
        not isinstance(pair, (tuple, list))
        or len(pair) != 2
        or any(type(n) is not int or n < 0 for n in pair)
    ):
        raise ValueError(f"Give {name} active and idle replica-seconds as nonnegative integers.")
    active, idle = pair
    # Only the single minimum replica can be idle. Every scaled-out replica is active.
    available = SECONDS - idle
    if not available <= active <= MAX_REPLICAS * available:
        raise ValueError(f"Check {name} totals against 1–3 replicas for 730 hours.")
    return {"active": active, "idle": idle}


def estimate(workflow, stockroom, *, grants):
    usage = {
        "workflow": _validate("workflow", workflow),
        "stockroom": _validate("stockroom", stockroom),
    }
    active = sum(item["active"] for item in usage.values())
    idle = sum(item["idle"] for item in usage.values())
    if grants not in ("exhausted", "full"):
        raise ValueError("Specify exhausted or full subscription grants.")
    if grants == "full" and active and idle:
        raise ValueError(
            "Full grants require entirely active or entirely idle usage across both apps."
        )
    charges = {}
    total = Decimal(0)
    for state, seconds, path in (("Active", active, ACTIVE), ("Idle", idle, IDLE)):
        if not seconds:
            continue
        for resource, (unit, allocation, grant) in RESOURCES.items():
            meter = f"Standard {resource} {state} Usage"
            meter_id, rate = _rate(path, meter, unit)
            quantity = seconds * allocation
            free = min(quantity, grant) if grants == "full" else 0
            charge = (quantity - free) * rate
            charges[meter] = {
                "meterId": meter_id,
                "unit": unit,
                "quantity": format(quantity, "f"),
                "included": str(free),
                "unitUSD": format(rate, "f"),
                "monthlyUSD": format(charge, "f"),
            }
            total += charge
    return {
        "scope": "East US 2 Consumption replica compute only, 730 hours.",
        "snapshot": SNAPSHOT,
        "replicaSeconds": usage,
        "grants": grants,
        "meters": charges,
        "monthlyUSD": format(total, "f"),
    }


class _Once(argparse.Action):
    def __call__(self, parser, namespace, values, option_string=None):
        if getattr(namespace, self.dest) is not None:
            parser.error(f"Specify {option_string} once.")
        setattr(namespace, self.dest, values)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--grants", action=_Once, choices=("exhausted", "full"), required=True)
    parser.add_argument(
        "--example", action=_Once, choices=EXAMPLES, help="Apply a planning case to both apps."
    )
    for service in ("workflow", "stockroom"):
        parser.add_argument(
            "--" + service, action=_Once, nargs=2, type=int, metavar=("ACTIVE", "IDLE")
        )
    args = parser.parse_args(argv)
    if args.example:
        if args.workflow or args.stockroom:
            parser.error("Choose an example or supply both measured pairs.")
        args.workflow = args.stockroom = EXAMPLES[args.example]
    try:
        result = estimate(args.workflow, args.stockroom, grants=args.grants)
    except (ValueError, InvalidOperation, csv.Error, KeyError, OSError) as error:
        parser.error(str(error))
    if args.example:
        result["illustrativeScenario"] = args.example
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
