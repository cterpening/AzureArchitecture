"""Estimate selected VM Backup or Site Recovery charges from an existing inventory."""

import argparse
import calendar
import csv
import json
import re
from collections import Counter
from datetime import date
from decimal import ROUND_CEILING, ROUND_HALF_UP, Decimal
from pathlib import Path

SNAPSHOT = "2026-12-13"
RATES = Path(__file__).with_name("optional-rates.csv")
REDUNDANCY = ("LRS", "ZRS", "GRS", "RA-GRS")


def _rate(service, region, name, unit):
    with RATES.open(encoding="utf-8-sig", newline="") as stream:
        matches = [
            row
            for row in csv.DictReader(stream, strict=True)
            if row["serviceName"] == service
            and row["armRegionName"] == region
            and row["meterName"] == name
        ]
    if len(matches) != 1:
        raise ValueError(f"Expected a single price for {name}.")
    row = matches[0]
    price = Decimal(row["unitPrice"])
    if (
        row["unitOfMeasure"] != unit
        or row["currencyCode"] != "USD"
        or row["type"] != "Consumption"
        or not row["meterId"]
        or not row["effectiveStartDate"]
        or row["effectiveStartDate"][:10] > SNAPSHOT
        or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
        or Decimal(row["tierMinimumUnits"]) != 0
        or not price.is_finite()
        or price <= 0
    ):
        raise ValueError(f"Invalid rate for {name}.")
    return price, row["meterId"]


def _gb(value):
    if not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,9})?", value):
        raise ValueError("Specify nonnegative GB as decimal numbers without unit labels.")
    return Decimal(value)


def _usd(value):
    return str(value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP))


def backup(sizes, redundancy, stored):
    """Steady full month. Size each Azure VM independently before compression."""
    if not sizes or redundancy not in REDUNDANCY:
        raise ValueError("Specify a protected size for each VM and the vault redundancy.")
    units = Decimal(0)
    bands = Counter()
    for size in sizes:
        gb = _gb(size)
        if gb == 0:
            raise ValueError("Provide a measured positive size for each protected VM.")
        if gb <= 50:
            bands["upTo50GB"] += 1
            units += Decimal("0.5")
        else:
            bands["over50Through500GB" if gb <= 500 else "above500GB"] += 1
            units += (gb / 500).to_integral_value(rounding=ROUND_CEILING)
    volume = _gb(stored)
    fee, vm_id = _rate("Backup", "eastus2", "Azure VM Protected Instance", "1/Month")
    price, storage_id = _rate(
        "Backup", "eastus2", f"Standard {redundancy} Data Stored", "1 GB/Month"
    )
    return {
        "scope": "East US 2 Azure VM protection and Standard vault storage only. Full month.",
        "snapshot": SNAPSHOT,
        "VMsBySourceSize": dict(bands),
        "protectedInstanceUnits": str(units),
        "instanceMeter": vm_id,
        "instanceUnitUSD": str(fee),
        "protectedVMsUSD": _usd(units * fee),
        "storageMeter": storage_id,
        "redundancy": redundancy,
        "storedGBMonths": str(volume),
        "storageUnitUSD": str(price),
        "vaultStorageUSD": _usd(volume * price),
        "incrementalMonthlyUSD": _usd(units * fee + volume * price),
    }


def recovery(month, intervals):
    """Average daily paid instances, one continuous protection interval per machine."""
    if not intervals or not re.fullmatch(r"[0-9]{4}-[0-9]{2}", month):
        raise ValueError("Specify YYYY-MM and protection dates for each instance.")
    first = date.fromisoformat(month + "-01")
    days = calendar.monthrange(first.year, first.month)[1]
    last = first.replace(day=days)
    eligible_days = 0
    protected_days = 0
    for since, through in intervals:
        if not all(re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", v) for v in (since, through)):
            raise ValueError("Use YYYY-MM-DD for both protection dates.")
        start, end = date.fromisoformat(since), date.fromisoformat(through)
        if start > end or end < first or start > last:
            raise ValueError("Each protection interval must overlap the selected month.")
        start_in_month, end_in_month = max(start, first), min(end, last)
        length = (end_in_month - start_in_month).days + 1
        free_left = max(0, 31 - (start_in_month - start).days)
        protected_days += length
        eligible_days += max(0, length - free_left)
    price, meter = _rate("Azure Site Recovery", "Global", "VM Replicated to Azure", "1/Month")
    return {
        "scope": "Site Recovery replication to Azure only. Excludes storage, transfer and failover.",
        "snapshot": SNAPSHOT,
        "month": month,
        "daysInMonth": days,
        "protectedInstanceDays": protected_days,
        "freeInstanceDays": protected_days - eligible_days,
        "billableInstanceDays": eligible_days,
        "meter": meter,
        "monthlyUnitUSD": str(price),
        "incrementalMonthlyUSD": _usd(price * eligible_days / days),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    vault = modes.add_parser("backup", help="Full-month East US 2 Azure VM backup")
    vault.add_argument("--vm-gb", required=True, action="append", help="Repeat once per VM")
    vault.add_argument("--redundancy", required=True, choices=REDUNDANCY)
    vault.add_argument("--stored-gb-months", required=True)
    asr = modes.add_parser("recovery", help="Per-instance protection to Azure")
    asr.add_argument("--month", required=True, metavar="YYYY-MM")
    asr.add_argument(
        "--protected",
        nargs=2,
        required=True,
        action="append",
        metavar=("FIRST_DAY", "THROUGH_DAY"),
        help="Inclusive dates, repeat per VM",
    )
    args = parser.parse_args()
    try:
        if args.mode == "backup":
            result = backup(args.vm_gb, args.redundancy, args.stored_gb_months)
        else:
            result = recovery(args.month, args.protected)
    except (ValueError, OSError, ArithmeticError, csv.Error, KeyError) as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
