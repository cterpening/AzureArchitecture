"""Price steady-state interactive Analytics retention separately from ingestion."""

import argparse
import csv
import json
import re
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

RATES = Path(__file__).with_name("fixtures") / "retention-rates.csv"
SNAPSHOT = "2026-12-13"


def rate(region):
    with RATES.open(encoding="utf-8-sig", newline="") as stream:
        matches = [r for r in csv.DictReader(stream, strict=True) if r["armRegionName"] == region]
    if len(matches) != 1:
        raise ValueError("Select one region in the pinned retention rate file.")
    row = matches[0]
    price = Decimal(row["unitPrice"])
    if (
        row["serviceName"] != "Log Analytics"
        or row["productName"] != "Log Analytics"
        or row["skuName"] != "Analytics Logs"
        or row["meterName"] != "Analytics Logs Data Retention"
        or row["unitOfMeasure"] != "1 GB/Month"
        or row["type"] != "Consumption"
        or row["currencyCode"] != "USD"
        or not row["meterId"]
        or not row["effectiveStartDate"]
        or row["effectiveStartDate"][:10] > SNAPSHOT
        or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
        or Decimal(row["tierMinimumUnits"]) != 0
        or not price.is_finite()
        or price <= 0
    ):
        raise ValueError("Check the interactive retention schedule.")
    return price, row["meterId"]


def estimate(region, monthly_gb, days, included_days):
    """One eligible table class, constant daily flow over the entire retention window."""
    if not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,12})?", monthly_gb):
        raise ValueError("Supply nonnegative decimal GB before ingestion allowances.")
    if type(days) is not int or not 4 <= days <= 730 or included_days not in (31, 90):
        raise ValueError("Specify 4–730 interactive days and a 31- or 90-day inclusion.")
    price, meter = rate(region)
    paid_days = max(0, days - included_days)
    # 365/12 days per average month, consistent with the published sizing examples.
    extra = Decimal(monthly_gb) * 12 * paid_days / 365
    return {
        "scope": "Steady-state interactive retention only. Excludes ingestion and archive.",
        "snapshot": SNAPSHOT,
        "region": region,
        "monthlyGB": monthly_gb,
        "retentionDays": days,
        "includedDays": included_days,
        "paidDays": paid_days,
        "averageExtraGB": format(extra, ".9f"),
        "meterId": meter,
        "usdPerGBMonth": str(price),
        "unroundedMonthlyUSD": format(extra * price, "f"),
        "monthlyUSD": str((extra * price).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--region", required=True)
    parser.add_argument("--monthly-gb", required=True, help="Average monthly billable Analytics GB")
    parser.add_argument("--days", required=True, type=int, help="Interactive retention days")
    parser.add_argument("--included-days", required=True, type=int, choices=(31, 90))
    args = parser.parse_args()
    try:
        result = estimate(args.region, args.monthly_gb, args.days, args.included_days)
    except (ValueError, ArithmeticError, OSError, KeyError, csv.Error) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
