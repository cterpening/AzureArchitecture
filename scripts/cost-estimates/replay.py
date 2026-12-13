"""Replay a supported standalone import with local starter profiles and pinned rates."""

import argparse
from pathlib import Path
from tempfile import TemporaryDirectory

from azure_cost_est.estimator.orchestrator import read_estimate_requests, run_estimate
from azure_cost_est.validation.preflight import validate_requests
from inventory import ROOT
from profiles import definitions


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--catalog", type=Path, default=ROOT / "catalog/cost-rates.csv")
    args = parser.parse_args()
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
            explain=True,
        )
    print(result.summary_json_path)
    if result.incomplete_count or result.error_count or result.warning_count:
        raise SystemExit("Review the report before using any subtotal.")


if __name__ == "__main__":
    main()
