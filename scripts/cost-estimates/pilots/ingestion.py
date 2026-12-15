"""Reprice Analytics Logs ingestion for one workspace and billing month."""

import argparse
import calendar
import csv
import json
import re
from collections import defaultdict
from datetime import date
from decimal import Decimal
from pathlib import Path

RATES = Path(__file__).resolve().parents[3] / "catalog/cost-rates.csv"
METERS = {
    "eastus2": "ec00a25a-ab14-4b7b-a94f-66581f123295",
    "eastus": "ffbd06c0-e72e-42b6-b612-f03144b476df",
    "westus2": "ffbd06c0-e72e-42b6-b612-f03144b476df",
}
SNAPSHOT = "2026-12-13"
HEADER = ["Month", "Table", "Plan", "IsBillable", "QuantityUnit", "Quantity"]
TABLES = {"ContainerLogV2", "InsightsMetrics", "Perf", "Heartbeat", "KubePodInventory"}
PLANS = {"Analytics", "Basic", "Auxiliary"}


def price(region):
    if region not in METERS:
        raise ValueError("Use a region in the saved Analytics Logs rate snapshot.")
    with RATES.open(encoding="utf-8-sig", newline="") as source:
        rows = [
            r
            for r in csv.DictReader(source, strict=True)
            if r["meterId"] == METERS[region] and r["armRegionName"] == region
        ]
    if len(rows) != 2:
        raise ValueError("Expected two tiers for the saved Analytics Logs ingestion meter.")
    for row in rows:
        if (
            row["serviceName"] != "Log Analytics"
            or row["productName"] != "Log Analytics"
            or row["meterName"] != "Analytics Logs Data Ingestion"
            or row["skuName"] != "Analytics Logs"
            or row["unitOfMeasure"] != "1 GB"
            or row["type"] != "Consumption"
            or row["currencyCode"] != "USD"
            or not row["effectiveStartDate"]
            or row["effectiveStartDate"][:10] > SNAPSHOT
            or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
        ):
            raise ValueError("Unexpected Analytics Logs meter or effective date.")
    bands = {Decimal(r["tierMinimumUnits"]): Decimal(r["unitPrice"]) for r in rows}
    if set(bands) != {0, 5} or bands[0] != 0 or not bands[5].is_finite() or bands[5] <= 0:
        raise ValueError("Check the Analytics Logs allowance and price.")
    return Decimal(5), bands[5]


def _number(text):
    if not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,9})?", text):
        raise ValueError("Expected a nonnegative decimal quantity.")
    return Decimal(text)


def _exact(amount):
    return format(amount.normalize(), "f")


def _demo(mode):
    """Simulate a daily event schedule. All byte sizes are hypothetical."""
    # Table, billable flag, assumed billed bytes per event and events per minute.
    streams = [
        ("ContainerLogV2", "true", 1000, 100),
        ("InsightsMetrics", "true", 500, 20),
        ("Perf", "true", 250, 40),
        ("Heartbeat", "false", 100, 1),
    ]
    for table, billable, size, base in streams:
        daily_bytes = 0
        for minute in range(24 * 60):
            burst = mode == "burst" and table == "ContainerLogV2" and minute < 120
            daily_bytes += (base + (400 if burst else 0)) * size
        mb = Decimal(daily_bytes * 30) / 1_000_000
        yield ["2026-11", table, "Analytics", billable, "Mbytes", _exact(mb)]


def _export(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        reader = csv.reader(source, strict=True)
        if next(reader, None) != HEADER:
            raise ValueError("Use the exact sanitized Usage export columns in INGESTION.md.")
        yield from reader


def estimate(prior_gb, *, usage=None, demo=None, region="eastus2"):
    if (usage is None) == (demo is None) or demo not in (None, "normal", "burst"):
        raise ValueError("Choose one Usage CSV or a supported demo.")
    prior = _number(prior_gb)
    totals = defaultdict(Decimal)
    excluded = defaultdict(Decimal)
    seen = set()
    month = None
    rows = _demo(demo) if demo else _export(usage)
    for line, row in enumerate(rows, 2):
        if len(row) != len(HEADER):
            raise ValueError(f"Check columns on line {line}.")
        period, table, plan, flag, unit, quantity = row
        if not re.fullmatch(r"[0-9]{4}-(?:0[1-9]|1[0-2])", period) or period.startswith("0000"):
            raise ValueError(f"Use a calendar month in YYYY-MM on line {line}.")
        if month is not None and month != period:
            raise ValueError("Use a single complete billing month.")
        month = period
        if table not in TABLES and not re.fullmatch(r"Table[1-9][0-9]{0,4}", table):
            raise ValueError(f"Replace custom names with unique table aliases on line {line}.")
        billable = flag.lower()
        if billable not in ("true", "false") or unit != "Mbytes":
            raise ValueError(f"Expected IsBillable and Mbytes on line {line}.")
        if plan not in PLANS and not (plan == "" and billable == "false"):
            raise ValueError(f"Confirm the table plan on line {line}.")
        key = (table, plan, billable)
        if key in seen:
            raise ValueError(f"Duplicate table, plan and billability group on line {line}.")
        seen.add(key)
        gb = _number(quantity) / 1000
        if billable == "false":
            excluded["nonbillable"] += gb
        elif plan != "Analytics":
            excluded[plan] += gb
        else:
            totals[table] += gb
    if not totals:
        raise ValueError("No billable Analytics groups. An absent quantity is unknown.")
    allowance, rate = price(region)
    gross = sum(totals.values())
    applied = min(gross, max(Decimal(0), allowance - prior))
    charged = gross - applied
    start = date.fromisoformat(month + "-01")
    return {
        "scope": "Replace the example ingestion line only. Excludes retention and other meters.",
        "mode": f"synthetic-{demo}" if demo else "user-supplied-usage",
        "month": month,
        "daysInMonth": calendar.monthrange(start.year, start.month)[1],
        "snapshot": SNAPSHOT,
        "region": region,
        "meterId": METERS[region],
        "usdPerGB": _exact(rate),
        "byTableGB": {k: _exact(v) for k, v in sorted(totals.items())},
        "excludedGB": {k: _exact(v) for k, v in sorted(excluded.items())},
        "billableGB": _exact(gross),
        "priorSharedGB": _exact(prior),
        "allowanceUsedGB": _exact(applied),
        "chargeableGB": _exact(charged),
        "monthlyUSD": _exact(charged * rate),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--demo", choices=("normal", "burst"), help="Synthetic 30-day schedule")
    source.add_argument("--usage", type=Path, help="Sanitized monthly CSV from INGESTION.md")
    parser.add_argument("--prior-gb", required=True, help="Other eligible GB already allocated")
    parser.add_argument("--region", choices=tuple(METERS), default="eastus2")
    args = parser.parse_args()
    try:
        result = estimate(args.prior_gb, usage=args.usage, demo=args.demo, region=args.region)
    except (OSError, csv.Error, UnicodeError, KeyError, ArithmeticError):
        parser.error("Check the sanitized input and local pricing catalog.")
    except ValueError as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
