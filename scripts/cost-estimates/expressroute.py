"""One full month of a Standard 200 Mbps Metered Data circuit and outbound traffic."""

import argparse
import csv
import json
import re
from datetime import date
from decimal import Decimal
from pathlib import Path

from rate_watch import normalize

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parents[1] / "catalog" / "cost-rates.csv"
OPTIONAL = HERE / "optional-rates.csv"
SNAPSHOT = date(2026, 12, 13)
ZONES = (1, 2, 3, 4)
CIRCUIT = "Standard Metered Data 200 Mbps Circuit"
OUTBOUND = "Metered Data - Data Transfer Out"


def _meter(path, zone, name, unit):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = [
            normalize(row)
            for row in csv.DictReader(stream, strict=True)
            if row["armRegionName"] == zone
            and row["meterName"] == name
            and row["skuName"] == "200 Mbps Metered Data"
        ]
    if len(rows) != 1:
        raise ValueError(f"Expected one {name} schedule for {zone}.")
    rate = rows[0]
    end = rate["effectiveEndDate"]
    if not (
        rate["serviceName"] == rate["productName"] == "ExpressRoute"
        and rate["unitOfMeasure"] == unit
        and rate["tierMinimumUnits"] == 0
        and rate["unitPrice"] > 0
        and rate["effectiveStartDate"].date() <= SNAPSHOT
        and (end is None or SNAPSHOT < end.date())
    ):
        raise ValueError(f"Verify {name} in {zone} for {SNAPSHOT}.")
    return rate


def estimate(zone, outbound_gb):
    if type(zone) is not int or zone not in ZONES:
        raise ValueError("Choose commercial peering zone 1, 2, 3 or 4.")
    if not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,9})?", str(outbound_gb)):
        raise ValueError("Supply nonnegative outbound GB as a plain decimal number.")
    gb = Decimal(str(outbound_gb))
    location = f"Zone {zone}"
    circuit = _meter(CATALOG if zone == 1 else OPTIONAL, location, CIRCUIT, "1/Month")
    data = _meter(OPTIONAL, location, OUTBOUND, "1 GB")
    if any(circuit[k] != data[k] for k in ("productId", "skuId")):
        raise ValueError("Circuit and outbound meters must share an ExpressRoute SKU.")
    egress = gb * data["unitPrice"]
    total = circuit["unitPrice"] + egress
    return {
        "scope": __doc__,
        "snapshot": str(SNAPSHOT),
        "billingZone": location,
        "skuId": circuit["skuId"],
        "circuitMeter": circuit["meterId"],
        "circuitMonthUSD": str(circuit["unitPrice"]),
        "outboundMeter": data["meterId"],
        "outboundGB": str(gb),
        "outboundUSDPerGB": str(data["unitPrice"]),
        "outboundUSD": format(egress, "f"),
        "monthlyUSD": format(total, "f"),
        "annualUSD": format(total * 12, "f"),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--zone", type=int, choices=ZONES, required=True, action="append")
    parser.add_argument("--outbound-gb", required=True, action="append")
    args = parser.parse_args(argv)
    if len(args.zone) != 1 or len(args.outbound_gb) != 1:
        parser.error("Give one peering zone and one monthly outbound volume.")
    try:
        print(json.dumps(estimate(args.zone[0], args.outbound_gb[0]), indent=2))
    except (ValueError, KeyError, OSError, csv.Error) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
