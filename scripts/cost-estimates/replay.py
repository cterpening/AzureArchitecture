"""Replay a supported standalone import with local starter profiles and pinned rates."""

import argparse
import csv
from pathlib import Path
from tempfile import TemporaryDirectory

from batch import PILOT, PILOT_DATE
from inventory import ROOT
from profiles import definitions


def snapshot_date(catalog):
    """Read the date for a published schedule. Custom catalogs use current rates."""
    path = catalog.resolve()
    if path == (ROOT / PILOT / "examples/cost-estimate/retail.csv").resolve():
        return PILOT_DATE
    if path != (ROOT / "catalog/cost-rates.csv").resolve():
        return None
    with (ROOT / "catalog/cost-estimates.csv").open(encoding="utf-8-sig", newline="") as stream:
        rows = csv.DictReader(stream, strict=True)
        fields = rows.fieldnames or []
        if fields.count("Path") != 1 or fields.count("Snapshot") != 1:
            raise ValueError("Expected Path and Snapshot columns in cost-estimates.csv.")
        dates = {row["Snapshot"] for row in rows if row["Path"] != PILOT}
    if len(dates) != 1 or not all(dates):
        raise ValueError("Expected one published rate snapshot date. Supply --as-of explicitly.")
    return dates.pop()


def main():
    from azure_cost_est.estimator.orchestrator import read_estimate_requests, run_estimate
    from azure_cost_est.pricing.client import pricing_instant
    from azure_cost_est.validation.preflight import validate_requests

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--catalog", type=Path, default=ROOT / "catalog/cost-rates.csv")
    parser.add_argument(
        "--as-of",
        help="ISO date or timestamp. Defaults to the published snapshot or now for a custom catalog.",
    )
    args = parser.parse_args()
    try:
        instant = pricing_instant(
            args.as_of if args.as_of is not None else snapshot_date(args.catalog)
        )
    except (OSError, ValueError, csv.Error) as exc:
        parser.error(str(exc))
    with TemporaryDirectory() as tmp:
        registry = definitions(tmp)
        requests = read_estimate_requests(str(args.inventory), definitions_dir=registry)
        report = validate_requests(requests, definitions_dir=registry)
        if report.findings:
            raise SystemExit(report.findings)
        result = run_estimate(
            str(args.inventory),
            str(args.output),
            definitions_dir=registry,
            retail_catalog_path=str(args.catalog),
            pricing_as_of=instant,
            explain=True,
        )
    print(result.summary_json_path)
    if result.incomplete_count or result.error_count or result.warning_count:
        raise SystemExit("Review the report before using any subtotal.")


if __name__ == "__main__":
    main()
