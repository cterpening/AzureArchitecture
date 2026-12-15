"""Check strict, offline workload selection without generating files."""

import unittest

from quote_profiles import PROFILES
from quote_rates import RateBook
from quote_selection import _INDEX, TITLES, _key, select


class QuoteSelectionTests(unittest.TestCase):
    def test_every_retail_service_points_to_its_workload(self):
        book = RateBook()
        for case, profile in PROFILES.items():
            for item in profile.items:
                for meter in item.meters:
                    row = book.price(
                        meter.id, meter.region or profile.region, meter.unit, 1, sku_id=meter.sku
                    )
                    self.assertIn(case, _INDEX[_key(row["serviceName"])])

    def test_all_ids_paths_and_tab_titles_round_trip(self):
        self.assertEqual(set(TITLES), set(PROFILES))
        self.assertEqual(len({title.casefold() for title in TITLES.values()}), 16)
        self.assertEqual(set.union(*_INDEX.values()), set(PROFILES))
        for case, profile in PROFILES.items():
            title = TITLES[case]
            self.assertTrue(0 < len(title) <= 28)
            self.assertNotRegex(title, r"[\[\]:*?/\\\x00-\x1f]|^'|'$")
            for name in (case, title, profile.path, profile.path.replace("/", "\\") + "\\"):
                with self.subTest(name=name):
                    self.assertEqual(select([name.upper()]), [case])
        self.assertEqual(
            [TITLES[k] for k in ("cdc", "ibm-mq", "network-security")],
            ["Mainframe CDC", "IBM MQ", "Network security"],
        )

    def test_workload_and_service_names_select_each_case(self):
        examples = {
            "  Db2   CDC  ": "cdc",
            "Azure Firewall": "tic-export",
            "Logic Apps Standard": "ibm-mq",
            "Azure SQL Managed Instance": "ims",
            "z/OS OLTP": "zos",
            "SAP HANA": "sap",
            "IBM Power": "skytap",
            "Azure Container Registry": "aks-release",
            "NSG": "network-security",
            "Azure Virtual Desktop": "avd-local",
            "Microsoft Sentinel": "xdr",
            "Exchange Online": "exchange",
            "subscription_vending": "vending",
            "Microsoft Defender for Servers": "benchmark",
            "Azure Managed Redis": "connected",
            "In-cluster journal": "edge",
        }
        self.assertEqual(select(list(examples)), list(examples.values()))

    def test_groups_intersect_only_within_each_entry_and_preserve_first_seen_order(self):
        entries = [
            "Event Hubs + Azure Firewall",
            "SQL+AKS",
            "SQL MI",
            "AKS + ACR",
            "Azure Event Hubs + Capture",
            "Storage + Queue Storage",
            "Azure Firewall",
            "Event Hub + tic-export",
            "ibm_mq",
            "Arc + edge",
            "log analytics+Exchange",
            "Microsoft Defender for Cloud + Sentinel",
            "Storage + skytap",
        ]
        self.assertEqual(
            select(entries),
            [
                "tic-export",
                "zos",
                "ims",
                "aks-release",
                "cdc",
                "ibm-mq",
                "edge",
                "exchange",
                "xdr",
                "skytap",
            ],
        )
        self.assertEqual(select(["SQL Database", "ACR"]), ["zos", "aks-release"])
        with self.assertRaisesRegex(ValueError, "Entry 2.*Ambiguous"):
            select(["Azure Firewall", "Event Hubs"])

    def test_each_ambiguous_service_lists_exactly_its_candidates(self):
        for name, expected in (
            ("Event Hubs", {"cdc", "tic-export"}),
            ("Azure SQL", {"ims", "zos"}),
            ("Blob Storage", {"ibm-mq", "skytap"}),
            ("Azure Kubernetes Service", {"zos", "aks-release"}),
            ("Defender", {"xdr", "benchmark"}),
            ("Redis + Arc", {"connected", "edge"}),
            ("Log Analytics", {"network-security", "avd-local", "exchange", "vending"}),
        ):
            with self.subTest(name=name), self.assertRaises(ValueError) as error:
                select([name])
            message = str(error.exception)
            self.assertIn("Ambiguous", message)
            self.assertIn("+", message)
            self.assertEqual({k for k in PROFILES if f"{k} (" in message}, expected)

    def test_all_failures_reported_without_partial_selection_or_fuzzy_matches(self):
        entries = ["Event Hubs", "ibm-mq", "SQL Database+ACR", "TIC +", "AZure SQ", "", None]
        with self.assertRaises(ValueError) as error:
            select(entries)
        lines = str(error.exception).splitlines()
        self.assertEqual(len(lines), 6)
        for line, position in zip(lines, [1, 3, 4, 5, 6, 7]):
            self.assertTrue(line.startswith(f"Entry {position}."))
        self.assertIn("separate entries", lines[1])
        self.assertIn("zos", lines[1])
        self.assertIn("aks-release", lines[1])
        self.assertIn("AZure SQ", lines[3])
        for bad in (None, "cdc", [], ["SAP++VM"], ["Event Hubs + unsupported"], ["AKS, ACR"]):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                select(bad)
