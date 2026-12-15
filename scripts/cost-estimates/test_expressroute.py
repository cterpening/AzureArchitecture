"""Compare the private peering fixture and retail schedules with eight calculator runs."""

import io
import json
import unittest
from contextlib import redirect_stdout
from decimal import Decimal
from unittest.mock import patch

import batch
import expressroute as er
import independent_prices
import inventory
import network

CASE = "networking/expressroute-vpn-coexist/private-peering"
SERVICE = "Networking_ExpressRouteCircuits"
INPUT = {
    "BillingZone": "Zone 1",
    "CircuitTier": "Standard",
    "DataPlan": "Metered Data",
    "Bandwidth": "200 Mbps",
    "CircuitMonths": 1,
}


class ExpressRouteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = CASE + "/terraform"
        docs = inventory.parse(folder)
        cls.source = next(
            block["azurerm_express_route_circuit"]["main"]
            for block in docs["main.tf"]["resource"]
            if "azurerm_express_route_circuit" in block
        )
        cls.rows, cls.gaps, _, cls.used = inventory.extract(CASE, folder, docs)
        (cls.circuit,) = [r for r in cls.rows if r["type"] == "azurerm_express_route_circuit"]

    def test_200_mbps_comes_from_a_test_fixture_without_a_real_site(self):
        self.assertFalse(self.gaps)
        self.assertEqual(self.source["bandwidth_in_mbps"], "${var.bandwidth_mbps}")
        self.assertIn("tests/peering.tftest.hcl#bandwidth_mbps", self.used)
        attrs = self.circuit["attrs"]
        self.assertEqual(attrs["bandwidth_in_mbps"], 200)
        self.assertIsNone(attrs["peering_location"])
        self.assertIsNone(attrs["service_provider_name"])
        ((service, fields, basis, note),), gaps = batch.mapping(self.circuit, self.rows)
        self.assertEqual((service, fields, basis), (SERVICE, INPUT, "capacity"))
        self.assertIn("test bandwidth", note)
        self.assertIn("outbound", " ".join(gaps))
        rates = independent_prices.Catalog()
        self.assertEqual(rates.monthly(dict(fields, ServiceId=service, Currency="USD")), 145)

    def test_unsupported_circuits_stay_unpriced(self):
        for change in (
            {"case": "another/root"},
            {"count": 2},
            {"count": True},
            {"bandwidth_in_mbps": None},
            {"bandwidth_in_mbps": 100},
            {"bandwidth_in_mbps": 200.0},
            {"bandwidth_in_gbps": 1},
            {"express_route_port_id": None},
            {"express_route_port_id": "direct"},
            {"sku": [{"tier": "Premium", "family": "MeteredData"}]},
            {"sku": [{"tier": "Standard", "family": "UnlimitedData"}]},
            {"sku": None},
            {"dynamic": [{"sku": {}}]},
        ):
            with self.subTest(change=change):
                row = self.circuit.copy()
                if "count" in change or "case" in change:
                    row.update(change)
                else:
                    row["attrs"] = dict(row["attrs"], **change)
                charges, gaps = network.map_resource(row, [row])
                self.assertFalse(charges)
                self.assertTrue(gaps)

    def test_four_zones_at_zero_and_1000_gb_against_december_15_calculator(self):
        catalog = independent_prices.Catalog(supplemental=er.OPTIONAL)
        for zone, suffix, rate, month, year in (
            (1, "01QS", "0.025", 170, 2040),
            (2, "01QL", "0.05", 195, 2340),
            (3, "01R4", "0.14", 285, 3420),
            (4, "021D", "0.1", 245, 2940),
        ):
            location = f"Zone {zone}"
            row = dict(INPUT, ServiceId=SERVICE, Currency="USD", BillingZone=location)
            (fixed,) = catalog.charges(row)
            self.assertEqual(fixed.bands, ((1, 145),))
            for gb, monthly, annual in ((0, 145, 1740), (1000, month, year)):
                with self.subTest(zone=zone, outbound=gb):
                    result = er.estimate(zone, gb)
                    self.assertEqual(result["circuitMeter"], fixed.meter_id)
                    self.assertEqual(result["skuId"], f"DZH318Z0BP53/{suffix}")
                    self.assertEqual(Decimal(result["outboundUSDPerGB"]), Decimal(rate))
                    self.assertEqual(Decimal(result["outboundUSD"]), monthly - 145)
                    self.assertEqual(Decimal(result["monthlyUSD"]), monthly)
                    self.assertEqual(Decimal(result["annualUSD"]), annual)

    def test_fractional_gb_without_intermediate_rounding(self):
        with redirect_stdout(io.StringIO()) as stdout:
            er.main(["--zone", "1", "--outbound-gb", "0.1"])
        result = json.loads(stdout.getvalue())
        self.assertEqual(Decimal(result["monthlyUSD"]), Decimal("145.0025"))
        self.assertEqual(Decimal(result["annualUSD"]), Decimal("1740.03"))

    def test_unsupported_inputs_and_mismatched_data_sku(self):
        for zone, gb in ((True, 1), (5, 0), (1, -1), (1, "1 TB"), (2, "NaN"), (3, "1e9")):
            with self.subTest(zone=zone, gb=gb), self.assertRaises(ValueError):
                er.estimate(zone, gb)
        mismatched = [{"productId": "ER", "skuId": code} for code in ("ER/1", "ER/2")]
        with (
            patch.object(er, "_meter", side_effect=mismatched),
            self.assertRaisesRegex(ValueError, "SKU"),
        ):
            er.estimate(1, 1000)
