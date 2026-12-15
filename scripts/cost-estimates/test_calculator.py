"""Replay the charges observed in the public Azure Pricing Calculator offline."""

import unittest
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path
from tempfile import TemporaryDirectory

import batch
import calculator_coverage as checks
import publish
import replay
import sizing


class CalculatorTests(unittest.TestCase):
    def test_sums_preserve_instances_missing_periods_and_rounding_bounds(self):
        item = {"ComparableUSD": "0.01", "ComparableAnnualUSD": ""}
        self.assertEqual(checks.component_sum([], "ComparableUSD", ""), ("", ""))
        self.assertEqual(
            checks.component_sum([item, item], "ComparableUSD", "0.01"), ("0.02", "0.01")
        )
        self.assertEqual(
            checks.component_sum(
                [item, {"ComparableAnnualUSD": "1.00"}], "ComparableAnnualUSD", "1.12"
            ),
            ("", ""),
        )
        with self.assertRaisesRegex(ValueError, "rounding tolerance"):
            checks.component_sum([item, item], "ComparableUSD", "0.00")

    def test_summary_compares_each_observed_period_before_aggregation(self):
        self.assertEqual(checks.difference_summary([]), "")
        annual_only = dict(CalculatorUSD="0.18", RetailUSD="0.184", CalculatorAnnualUSD="2.16")
        monthly_only = dict(CalculatorUSD="0.22", RetailUSD="0.225", CalculatorAnnualUSD="")
        text = checks.difference_summary([annual_only, annual_only, monthly_only, monthly_only])
        self.assertIn("monthly difference per configuration is $0.01", text)
        self.assertIn("annual difference is $0.05", text)
        self.assertIn("revealed 2 discrepancies", text)

    def test_comparable_charges_from_published_inventories(self):
        samples = checks.read_csv(checks.CHECKS)
        pilot = publish.ROOT / batch.PILOT / publish.DETAIL.parent / "retail.csv"
        jobs = {}
        for sample in samples:
            case, size = sample["Path"], sample["Size"]
            catalog = pilot if case == batch.PILOT else publish.CAT / "cost-rates.csv"
            job = jobs.setdefault(catalog, {})
            address, selected = checks.selection(sample, checks.inventory(case))
            records = []
            for row in selected:
                row["ResourceId"] = size + "/" + row["ResourceId"]
                records.append({"data": row})
            key = f"{size}/{case}/{address}"
            self.assertNotIn(key, job)
            job[key] = {"records": records, "sample": sample}

        for catalog, job in jobs.items():
            date = replay.snapshot_date(catalog)
            with TemporaryDirectory() as temp:
                batch.price(job, temp, catalog, as_of=date)
                publish.check(Path(temp), job, catalog, as_of=date)

            for key, item in job.items():
                with self.subTest(sample=key):
                    sample = item["sample"]
                    total = sum(r["result"]["totalMonthlyCost"] for r in item["records"])
                    for field, months in (("ComparableUSD", 1), ("ComparableAnnualUSD", 12)):
                        if months == 12 and not sample[field]:
                            continue
                        cents = (
                            (total * months)
                            .quantize(Decimal("1e-9"))
                            .quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
                        )
                        self.assertEqual(str(cents), sample[field], field)

    def test_priority_subtotals_from_calculator_without_estimator(self):
        # These charges have cent-exact subtotals. Other cases can require the
        # estimator's unrounded meter amounts, e.g. two Service Bus namespaces.
        samples = checks.read_csv(checks.CHECKS)
        observations = {}
        for sample in samples:
            selected = checks.selected_rows(sample, checks.inventory(sample["Path"]))
            inputs = checks.signature(selected)
            amount = Decimal(sample["ComparableUSD"])
            product = Decimal(sample["CalculatorProductUSD"])
            self.assertTrue(product.is_finite() and amount.is_finite(), sample)
            self.assertGreaterEqual(product, amount, sample)
            self.assertGreaterEqual(amount, 0, sample)
            exclusions = [Decimal(s) for s in sample["ExcludedUSD"].split(" + ") if s]
            self.assertTrue(all(v.is_finite() and v > 0 for v in exclusions), sample)
            self.assertEqual(amount + sum(exclusions), product, sample)
            if exclusions:
                self.assertIn("Excluded", sample["Notes"], sample)
            self.assertEqual(observations.setdefault(inputs, amount), amount, sample)

        priority = {
            "ai-ml/azure-applied-ai-services",
            "compute/aks-fleet-manager",
            "compute/azure-container-apps-jobs/atlas-private-link",
            "compute/azure-container-instances",
            "compute/azure-red-hat-openshift",
            "compute/service-fabric-managed",
            "data/azure-data-factory",
            "database/managed-redis",
            "database/sql-hyperscale",
            "devops/azure-load-testing-new",
            "devops/azure-managed-grafana",
            "hybrid/azure-vmware-solution",
            "industry/iot-hub-dps",
            "industry/sap-on-azure",
            "industry/sap-on-azure/netweaver-windows",
            "industry/sap-on-azure/oracle-production",
            "integration/apim-consumption",
            "integration/azure-event-grid",
            "networking/agic-aks/multitenant-gateway",
            "networking/ddos-protection",
            "networking/front-door-waf/multi-cdn-content",
            "networking/virtual-wan/massive-scale",
            "networking/virtual-wan/private-link-dns",
            "reliability/availability-zones",
            "security/azure-ddos-ip-protection",
            "storage/azure-container-storage",
            "web/azure-app-service-environment",
            "web/signalr-realtime",
        }
        published = {
            row["Path"]: row for row in checks.read_csv(publish.CAT / "cost-scenarios.csv")
        }
        for case in sorted(priority):
            rows = checks.inventory(case)
            for size in sizing.FACTORS:
                if case == "industry/sap-on-azure" and size == "S":
                    # The 2,500-operation Key Vault quote differs from retail.
                    # test_observed_differences_are_explicit_and_current checks it.
                    continue
                with self.subTest(case=case, size=size):
                    total = Decimal(0)
                    for address, group in checks.billing_groups(rows, size):
                        inputs = checks.signature(group)
                        self.assertIn(inputs, observations, address)
                        total += observations[inputs]
                    self.assertEqual(total, Decimal(published[case][f"{size}_Month"]))

    def test_small_endpoint_totals_preserve_subcent_usage(self):
        # The calculator displays $7.31/month and $87.66/year for one endpoint
        # at 0.25 GB each way. Using $7.31 twice would overstate the monthly total.
        case = "ai-ml/basic-foundry-chat/landing-zone"
        example = next(
            r for r in checks.read_csv(publish.CAT / "cost-scenarios.csv") if r["Path"] == case
        )
        observations = {
            checks.signature(checks.selected_rows(s, checks.inventory(s["Path"]))): s
            for s in checks.read_csv(checks.CHECKS)
            if s["Size"] == "S" and "Starter_PrivateEndpoint" in s["Service"]
        }
        groups = list(checks.billing_groups(checks.inventory(case), "S"))
        self.assertEqual(len(groups), 2)
        for _, group in groups:
            quote = observations[checks.signature(group)]
            self.assertEqual(quote["ComparableUSD"], "7.31")
            self.assertEqual(quote["ComparableAnnualUSD"], "87.66")
        annual = sum(
            Decimal(observations[checks.signature(group)]["ComparableAnnualUSD"])
            for _, group in groups
        )
        self.assertEqual(annual, Decimal(example["S_Year"]))
        self.assertEqual(annual / 12, Decimal(example["S_Month"]))

    def test_independent_components_retain_their_exact_addresses(self):
        case = "industry/sap-on-azure"
        rows = checks.inventory(case)
        groups = dict(checks.billing_groups(rows, "M"))
        prefix = case + "/azurerm_linux_virtual_machine.hana"
        compute = groups[prefix + "#1"]
        disks = groups[prefix + "#2"]
        self.assertEqual([r["ServiceId"] for r in compute], ["Compute_VM"])
        self.assertEqual([r["ServiceId"] for r in disks], ["Starter_DiskP15LRS"])
        sample = next(
            s
            for s in checks.read_csv(checks.CHECKS)
            if s["Path"] == case and s["Resource"].endswith("hana#1")
        )
        for suffix in ("hana#2", "hana"):
            with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
                address = sample["Resource"].removesuffix("hana#1") + suffix
                checks.selected_rows(dict(sample, Resource=address), rows)

    def test_partial_comparisons_cannot_claim_licensed_or_bundled_products(self):
        for sample in checks.read_csv(checks.CHECKS):
            if " + " not in sample["Service"]:
                continue
            rows = checks.inventory(sample["Path"])
            partial = dict(sample, Service=sample["Service"].split(" + ")[0])
            with self.assertRaisesRegex(ValueError, "Missing or ambiguous|Recheck"):
                checks.selected_rows(partial, rows)

    def test_basic_health_check_quote_cannot_cover_the_https_surcharge(self):
        case = "web/multi-region-web-app"
        groups = [
            (address, rows)
            for address, rows in checks.billing_groups(checks.inventory(case), "M")
            if any(r["ServiceId"].startswith("Starter_TrafficMonitor") for r in rows)
        ]
        self.assertEqual(len(groups), 2)
        self.assertNotEqual(groups[0][0], groups[1][0])
        self.assertCountEqual(
            [[r["ServiceId"] for r in rows] for _, rows in groups],
            [["Starter_TrafficMonitor"], ["Starter_TrafficMonitorHTTPS"]],
        )

    def test_sql_storage_is_independent_of_the_compute_and_license_bundle(self):
        case = "disaster-recovery/sql-auto-failover"
        groups = list(checks.billing_groups(checks.inventory(case), "M"))
        for region in ("eastus2", "westus2"):
            items = [
                rows
                for _, rows in groups
                if checks.pricing_region(rows) == region
                and rows[0]["ServiceId"] in {"DB_SqlDatabase", "Starter_SqlGPStorage"}
            ]
            self.assertCountEqual(
                [sorted(r["ServiceId"] for r in rows) for rows in items],
                [["DB_SqlDatabase", "Starter_SqlGPLicense"], ["Starter_SqlGPStorage"]],
            )
            storage = next(rows[0] for rows in items if len(rows) == 1)
            self.assertEqual(Decimal(storage["Quantity"]), Decimal("41.6"))

    def test_region_and_address_disambiguate_billing_groups(self):
        case = "industry/sap-on-azure"
        rows = checks.inventory(case)
        sample = next(
            s
            for s in checks.read_csv(checks.CHECKS)
            if s["Path"] == case and s["Service"] == "Starter_DiskP15LRS"
        )
        # The same pair of P15 disks appears against three different addresses.
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
            checks.selection(dict(sample, Resource=""), rows)
        with self.assertRaisesRegex(ValueError, "Missing or ambiguous"):
            checks.selection(dict(sample, Region="westus2"), rows)

    def test_coverage_for_every_published_size(self):
        report = checks.read_csv(checks.REPORT)
        self.assertEqual(report, list(checks.coverage()))
        guide = checks.GUIDE.read_text(encoding="utf-8")
        self.assertEqual(guide, checks.refresh_summary(guide, report))
        totals = {
            r["Path"]: int(r["PricedRows"])
            for r in checks.read_csv(publish.CAT / "cost-estimates.csv")
        }
        self.assertCountEqual(
            [(r["Path"], r["Size"]) for r in report],
            [(case, size) for case in totals for size in ("S", "M", "L", "XL")],
        )
        for row in report:
            matches = int(row["DirectRows"]) + int(row["SameInputsRows"])
            count = matches + int(row["RetailOnlyRows"]) + int(row["DifferentRows"])
            self.assertEqual(count, totals[row["Path"]], row)
            self.assertEqual(count == 0, row["MonthlyUSD"] == "", row)
            if count:
                self.assertGreater(matches, 0, row)
            complete = count > 0 and count == matches
            self.assertEqual(bool(row["QuotedComponentsMonthUSD"]), complete, row)
            if complete:
                difference = Decimal(row["QuotedComponentsMonthUSD"]) - Decimal(row["MonthlyUSD"])
                self.assertEqual(difference, Decimal(row["MonthRoundingDeltaUSD"]))
            else:
                self.assertFalse(row["MonthRoundingDeltaUSD"] or row["QuotedComponentsYearUSD"])
            self.assertEqual(
                bool(row["QuotedComponentsYearUSD"]), bool(row["YearRoundingDeltaUSD"])
            )

    def test_changed_usage_in_the_free_band_requires_a_new_observation(self):
        sample = next(
            s
            for s in checks.read_csv(checks.CHECKS)
            if s["Service"] == "Mgmt_LogAnalytics" and s["Size"] == "S"
        )
        rows = checks.inventory(sample["Path"])
        for row in rows:
            if row["ServiceId"] == sample["Service"]:
                row["IngestedGB"] = "12"  # 3 GB at S, still free but not the observed 2.5 GB.
        with self.assertRaisesRegex(ValueError, "Recheck calculator inputs"):
            checks.selected_rows(sample, rows)

    def test_matching_keeps_regions_quantities_and_bundles_distinct(self):
        endpoint = {"ServiceId": "Starter_PrivateEndpoint", "Region": "eastus", "Quantity": "730"}
        usage = {
            "ServiceId": "Networking_VirtualNetwork",
            "Region": "eastus",
            "PrivateLinkProcessedIngressGB": "1",
            "PrivateLinkProcessedEgressGB": "1",
        }
        observed = checks.signature([endpoint, usage])
        self.assertEqual(observed, checks.signature([dict(usage, Notes="different"), endpoint]))
        self.assertNotEqual(observed, checks.signature([endpoint]))
        self.assertNotEqual(observed, checks.signature([dict(endpoint, Region="eastus2"), usage]))
        self.assertNotEqual(observed, checks.signature([dict(endpoint, Quantity="731"), usage]))
        peering = {
            "ServiceId": "Networking_VirtualNetwork",
            "Region": "eastus",
            "IngressGB": "1",
            "EgressGB": "1",
        }
        self.assertNotEqual(observed, checks.signature([endpoint, peering]))


if __name__ == "__main__":
    unittest.main()
