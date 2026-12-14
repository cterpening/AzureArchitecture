"""Compute incremental charges for selected usage meters without modifying the catalog."""

import argparse
import csv
import json
import re
from collections import defaultdict
from decimal import Decimal
from pathlib import Path

RATES = Path(__file__).with_name("usage-rates.csv")
SNAPSHOT = "2026-12-13"
MODELS = {
    "logic": ("Logic Apps", "eastus2", {"Consumption"}),
    "documents": ("Azure Document Intelligence", "eastus2", {"S0"}),
    "maps": ("Azure Maps", "Global", {"Maps", "Location Insights"}),
}
UNITS = {"logic": "executions", "documents": "pages", "maps": "transactions"}


def _exact(value):
    return format(value.normalize(), "f")


def _schedules(model):
    """Load the applicable retail schedule in the units used by the CLI."""
    product, region, skus = MODELS[model]
    schedules = defaultdict(list)
    with RATES.open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream, strict=True):
            if row["Model"] != model:
                continue
            name = row["Input"]
            unit = "1K" if model != "logic" else ("1 GB/Month" if name == "retention" else "1")
            if (
                row["productName"] != product
                or row["armRegionName"] != region
                or row["skuName"] not in skus
                or row["unitOfMeasure"] != unit
                or row["type"] != "Consumption"
                or row["currencyCode"] != "USD"
                or not row["effectiveStartDate"]
                or row["effectiveStartDate"][:10] > SNAPSHOT
                or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
            ):
                raise ValueError(f"Unexpected rate for {name}. Check the pricing snapshot.")
            factor = 1000 if unit == "1K" else 1
            tier = Decimal(row["tierMinimumUnits"]) * factor
            price = Decimal(row["unitPrice"]) / factor
            schedules[name].append((tier, price, row["meterId"]))
    for name, bands in schedules.items():
        bands.sort()
        expected = 2 if model == "maps" or name in {"actions", "read"} else 1
        if (
            len(bands) != expected
            or bands[0][0] != 0
            or len({floor for floor, _, _ in bands}) != expected
            or len({meter for _, _, meter in bands}) != 1
            or any(not meter or floor < 0 or price < 0 for floor, price, meter in bands)
        ):
            raise ValueError(f"Invalid tier schedule for {name}.")
    return schedules


def _quantity(name, value):
    pattern = r"[0-9]{1,15}"
    if name == "retention":
        pattern += r"(?:\.[0-9]{1,9})?"
    if not re.fullmatch(pattern, value):
        raise ValueError("Supply nonnegative whole counts or decimal GB-months for retention.")
    return Decimal(value)


def _charge(bands, prior, quantity):
    """Intersect each price band with this workload's slice of the monthly usage."""
    end = prior + quantity
    total = Decimal(0)
    details = []
    for index, (floor, price, _) in enumerate(bands):
        ceiling = bands[index + 1][0] if index + 1 < len(bands) else end
        units = min(end, ceiling) - max(floor, prior)
        if units > 0:
            details.append({"quantity": _exact(units), "usdPerUnit": _exact(price)})
            total += units * price
    return total, details


def estimate(model, usage):
    """Price only explicitly selected meters, with prior usage for the same month and scope."""
    if model not in MODELS or not usage:
        raise ValueError("Select a supported model and provide at least one meter.")
    schedules = _schedules(model)
    total = Decimal(0)
    meters = {}
    for name, quantity_text, prior_text in usage:
        if name not in schedules:
            raise ValueError(f"Choose a {model} meter from {', '.join(sorted(schedules))}.")
        if name in meters:
            raise ValueError(f"Combine all {name} quantities before applying tiers.")
        quantity = _quantity(name, quantity_text)
        prior = _quantity(name, prior_text)
        if model == "maps" and prior + quantity >= 500_000:
            raise ValueError("Request volume pricing for 500,000 or more Maps transactions.")
        bands = schedules[name]
        subtotal, details = _charge(bands, prior, quantity)
        total += subtotal
        meters[name] = {
            "meterId": bands[0][2],
            "inputUnit": "GB-months" if name == "retention" else UNITS[model],
            "quantity": _exact(quantity),
            "priorSharedQuantity": _exact(prior),
            "bands": details,
            "monthlyUSD": _exact(subtotal),
        }
    return {
        "scope": "Incremental usage only. Excludes catalog charges and unlisted meters.",
        "snapshot": SNAPSHOT,
        "model": model,
        "region": MODELS[model][1],
        "meters": meters,
        "incrementalMonthlyUSD": _exact(total),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", choices=MODELS)
    parser.add_argument(
        "--usage",
        nargs=3,
        action="append",
        required=True,
        metavar=("METER", "QUANTITY", "PRIOR"),
        help="Monthly usage and other usage already allocated on the same meter. See USAGE.md.",
    )
    args = parser.parse_args()
    try:
        result = estimate(args.model, args.usage)
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
