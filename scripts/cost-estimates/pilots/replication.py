"""Measure synthetic block churn locally or price a separate month of transfer quantities."""

import argparse
import csv
import json
import re
from decimal import Decimal, localcontext
from pathlib import Path
from tempfile import TemporaryFile

RATES = Path(__file__).with_name("fixtures") / "replication-rates.csv"
SNAPSHOT = "2026-12-13"
BLOCK = 4096
PERIODS = {"10minutes": 1, "hourly": 6, "daily": 144}
METERS = {"10minutes": "Minutes", "hourly": "Hours", "daily": "Days"}


def _changed(before, after):
    """Count whole blocks that differ at the two observation points."""
    return sum(
        BLOCK for i in range(0, len(before), BLOCK) if before[i : i + BLOCK] != after[i : i + BLOCK]
    )


def experiment():
    """Replay a logical day in a temporary file. No clock waits or cloud calls."""
    patterns = {}
    for name in ("hot", "mixed", "spread"):
        logical = 0
        changed = dict.fromkeys(PERIODS, 0)
        with TemporaryFile() as disk:
            initial = bytes(PERIODS["daily"] * 4 * BLOCK)
            disk.write(initial)
            previous = dict.fromkeys(PERIODS, memoryview(initial))
            for tick in range(PERIODS["daily"]):
                if name == "hot":
                    offsets = (0, 0, 0, 0)
                elif name == "mixed":
                    offsets = (0, 0, 1, tick + 2)
                else:
                    offsets = range(tick * 4, tick * 4 + 4)
                for block in offsets:
                    disk.seek(block * BLOCK)
                    value = (logical // BLOCK + 1).to_bytes(4, "little")
                    logical += disk.write(value * (BLOCK // 4))
                disk.seek(0)
                current = memoryview(disk.read())
                for cadence, steps in PERIODS.items():
                    if (tick + 1) % steps == 0:
                        changed[cadence] += _changed(previous[cadence], current)
                        previous[cadence] = current
        patterns[name] = {"logicalWriteBytes": logical, "changedBlockBytes": changed}
    return {
        "scope": "Local synthetic file. Sum of changed blocks across intervals of one logical day.",
        "blockBytes": BLOCK,
        "patterns": patterns,
        "azureTransferBytes": None,
        "transferUSD": None,
    }


def _rate(schedule):
    if schedule is None:
        expected = (
            "Bandwidth",
            "eastus2",
            "Rtn Preference: MGN",
            "Standard",
            "Standard Inter-Region Data Transfer",
            "1 GB",
        )
    else:
        expected = (
            "Azure NetApp Files",
            "westus2",
            "Azure NetApp Files",
            "Cross Region Replication",
            f"Cross Region Replication {METERS[schedule]}",
            "1 GiB/Hour",
        )
    fields = (
        "serviceName",
        "armRegionName",
        "productName",
        "skuName",
        "meterName",
        "unitOfMeasure",
    )
    with RATES.open(encoding="utf-8-sig", newline="") as stream:
        matches = [
            r
            for r in csv.DictReader(stream, strict=True)
            if tuple(r[k] for k in fields) == expected
        ]
    if len(matches) != 1:
        raise ValueError("Expected one matching schedule. Check the retail snapshot.")
    row = matches[0]
    price = Decimal(row["unitPrice"])
    if (
        row["currencyCode"] != "USD"
        or row["type"] != "Consumption"
        or not row["meterId"]
        or not row["skuId"]
        or Decimal(row["tierMinimumUnits"]) != 0
        or not price.is_finite()
        or price <= 0
        or not row["effectiveStartDate"]
        or row["effectiveStartDate"][:10] > SNAPSHOT
        or (row["effectiveEndDate"] and row["effectiveEndDate"][:10] < SNAPSHOT)
    ):
        raise ValueError("Unexpected replication rate. Verify region, tier, currency and date.")
    return row["meterId"], price


def estimate(
    route,
    basis,
    *,
    delta_gb=None,
    schedule=None,
    baseline_gib=None,
    incremental_gib=None,
    resync_gib=None,
):
    """Compute one route for a single billing month. No time or compression multiplier."""
    if basis not in {"illustrative", "measured"}:
        raise ValueError("Label the transfer quantities as illustrative or measured.")
    anf = (schedule, baseline_gib, incremental_gib, resync_gib)
    if route == "eastus2-westus2" and all(v is None for v in anf):
        parts = {"billableDelta": delta_gb}
        scope, unit = "Azure VM Site Recovery monthly delta egress only", "GB"
    elif route == "eastus-westus2" and schedule in METERS and delta_gb is None:
        parts = {"baseline": baseline_gib, "incremental": incremental_gib, "resync": resync_gib}
        # The retail API label says 1 GiB/Hour. The service bills each replicated GiB
        # once, including resync. See Microsoft's worked example in REPLICATION.md.
        scope, unit = "NetApp Files monthly cross-region replication only", "GiB"
    else:
        raise ValueError("Unsupported route, schedule or transfer units.")
    if any(
        not isinstance(v, str) or not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,12})?", v)
        for v in parts.values()
    ):
        raise ValueError("Supply each quantity as a nonnegative decimal. Use 0 only if confirmed.")
    meter, price = _rate(schedule)
    with localcontext() as ctx:
        ctx.prec = 48
        total = sum(Decimal(v) for v in parts.values())
        return {
            "scope": scope,
            "basis": basis,
            "route": route,
            "schedule": schedule,
            "snapshot": SNAPSHOT,
            "meterId": meter,
            "quantities": parts,
            "unit": unit,
            "totalQuantity": format(total, "f"),
            "usdPerUnit": format(price, "f"),
            "incrementalMonthlyUSD": format(total * price, "f"),
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    modes.add_parser("experiment", help="Compare synthetic local writes with changed blocks")
    for name, route in (("asr", "eastus2-westus2"), ("netapp", "eastus-westus2")):
        mode = modes.add_parser(name, help=f"One month of transfer on {route}")
        mode.add_argument("--route", required=True, choices=[route])
        mode.add_argument("--basis", required=True, choices=("illustrative", "measured"))
        if name == "asr":
            mode.add_argument("--delta-gb", required=True, help="Billed regional delta egress GB")
        else:
            mode.add_argument("--schedule", required=True, choices=METERS)
            for phase in ("baseline", "incremental", "resync"):
                mode.add_argument(f"--{phase}-gib", required=True)
    args = vars(parser.parse_args())
    try:
        report = experiment() if args.pop("mode") == "experiment" else estimate(**args)
    except (ValueError, OSError, csv.Error, KeyError, ArithmeticError) as exc:
        parser.error(str(exc))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
