"""Run cost tests offline. The public runner omits only named private estimator tests."""

import argparse
import sys
import unittest
from pathlib import Path

ESTIMATOR_TESTS = {
    "test_example_prices.ExamplePriceTests.test_full_replay_of_example_inputs",
    "test_calculator.CalculatorTests.test_comparable_charges_from_published_inventories",
    "test_costs.CostTests.test_published_scopes_and_imports",
    "test_nat_pricing.NatGatewayTests.test_only_the_hourly_global_schedule_prices_multiple_gateways",
    "test_scenario_replay.ScenarioReplayTests.test_all_published_sizes_and_capacity",
    "test_snapshot_pricing.SnapshotTests.test_all_sizes_use_the_snapshot_and_pilot_keeps_its_own_date",
    "test_snapshot_pricing.SnapshotTests.test_incomplete_revisions_cannot_reuse_an_old_band_or_leak_into_the_export",
    "test_snapshot_pricing.SnapshotTests.test_json_price_digits_survive_revision_selection",
    "test_snapshot_pricing.SnapshotTests.test_open_ended_revisions_follow_the_estimator_regardless_of_row_order",
    "test_snapshot_pricing.SnapshotTests.test_replay_date_defaults_and_explicit_override",
    "test_sql_pricing.SqlPricingTests.test_licenses_match_distinct_global_products",
}


def cases(suite):
    for test in suite:
        if isinstance(test, unittest.TestSuite):
            yield from cases(test)
        else:
            yield test


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--public", action="store_true", help="run without access to AzureCostEstScripts"
    )
    args = parser.parse_args()
    suite = unittest.defaultTestLoader.discover(str(Path(__file__).resolve().parent))
    if args.public:
        tests = list(cases(suite))
        missing = ESTIMATOR_TESTS.difference(test.id() for test in tests)
        if missing:
            for error in unittest.defaultTestLoader.errors:
                print(error, file=sys.stderr)
            sys.exit(f"Estimator tests missing from discovery: {sorted(missing)}")
        print("Public suite omits these private estimator tests", file=sys.stderr)
        for name in sorted(ESTIMATOR_TESTS):
            print(f"  {name}", file=sys.stderr)
        suite = unittest.TestSuite(test for test in tests if test.id() not in ESTIMATOR_TESTS)
    if not suite.countTestCases():
        sys.exit("No cost tests discovered")
    return 0 if unittest.TextTestRunner().run(suite).wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
