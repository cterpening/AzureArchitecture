"""Read a single flat price from the supplemental retail snapshot."""

import csv
from decimal import Decimal
from pathlib import Path

SNAPSHOT = "2026-12-13"
RATES = Path(__file__).with_name("optional-rates.csv")


def flat_rate(service, region, name, unit):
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
