"""Check local model attempts independently from token pricing."""

import csv
import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from pilots import ai_tokens as ai

EXAMPLE = Path(__file__).with_name("fixtures") / "ai-stock-synthetic.csv"
CHAT = {
    "Month": "2026-12",
    "Basis": "Synthetic",
    "Role": "specialist",
    "Region": "eastus2",
    "DeploymentType": "Standard",
    "Model": "gpt-4o",
    "Version": "2024-11-20",
    "Attempts": 2,
    "MeteredCalls": 2,
    "InputTokens": 1000,
    "CachedInputTokens": 0,
    "OutputTokens": 250,
}


def review(*rows):
    with TemporaryDirectory() as folder:
        path = Path(folder) / "counts.csv"
        fields = list(rows[0]) if rows else ai.FIELDS
        with path.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=fields)
            writer.writeheader()
            writer.writerows(rows)
        return ai.usage(path)


class TokenTests(unittest.TestCase):
    def test_local_fan_out(self):
        with patch("socket.socket", side_effect=AssertionError("Offline only")):
            cases = ai.demo()["cases"]
        for name, calls, outcome in [
            ("direct", ["embedding", "specialist"], "answered"),
            ("ambiguous", ["embedding", "selector", "specialist"], "answered"),
            ("fallback", ["embedding", "specialist", "specialist"], "answered"),
            (
                "ambiguousFallback",
                ["embedding", "selector", "specialist", "specialist"],
                "answered",
            ),
            ("outage", ["embedding", "specialist", "specialist"], "unavailable"),
            ("abstain", ["embedding", "selector"], "no match"),
        ]:
            self.assertEqual(cases[name]["observedLocal"], {"attempts": calls, "outcome": outcome})
        self.assertEqual(
            cases["direct"]["syntheticUSDPer1000Turns"]["fullTokensOnFailure"], "5.50286"
        )
        self.assertEqual(
            cases["ambiguousFallback"]["syntheticUSDPer1000Turns"],
            {"noTokensOnFailure": "6.98786", "fullTokensOnFailure": "12.48786"},
        )

    def test_totals_are_not_multiplied_by_call_count(self):
        embedding = {
            **CHAT,
            "Role": "embedding",
            "Model": "text-embedding-3-large",
            "Version": "1",
            "InputTokens": 20,
            "OutputTokens": 0,
        }
        result = review(CHAT, embedding)
        self.assertEqual(result["submittedTokenUSD"], "0.00550286")
        self.assertEqual(result["attemptsWithoutUsage"], 0)

    def test_unobserved_attempts_stay_unknown(self):
        row = {**CHAT, "InputTokens": 0, "OutputTokens": 0, "MeteredCalls": 0}
        self.assertIsNone(review(row)["submittedTokenUSD"])
        result = ai.usage(EXAMPLE)
        self.assertEqual(result["attemptsWithoutUsage"], 100)
        self.assertEqual(result["submittedTokenUSD"], "3.3")
        self.assertEqual(result["basis"], "Synthetic")

    def test_reject_duplicates_ambiguous_period_and_mixed_workloads(self):
        for changes in (
            {},
            {"Role": "selector", "Basis": "Metered"},
            {"Role": "selector", "Month": "2026-11"},
            {"Role": "intake"},
        ):
            with self.assertRaises(ValueError):
                review(CHAT, {**CHAT, **changes})
        with self.assertRaises(ValueError):
            review()

    def test_reject_unpriced_dimensions_and_bad_counts(self):
        for field, value in [
            ("Region", "eastus"),
            ("DeploymentType", "GlobalStandard"),
            ("Model", "alias"),
            ("Version", "2024-05-13"),
            ("Month", "2026-13"),
            ("CachedInputTokens", 1),
            ("CachedInputTokens", ""),
            ("InputTokens", "0.1"),
            ("Attempts", 0),
            ("MeteredCalls", 3),
            ("OutputTokens", "-2"),
            ("Role", "unsupported"),
            ("Basis", "unknown"),
        ]:
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                review({**CHAT, field: value})

    def test_no_raw_message_fields_or_customer_labels(self):
        with self.assertRaises(ValueError) as error:
            review({**CHAT, "Prompt": "do not echo this"})
        self.assertNotIn("do not echo this", str(error.exception))
        self.assertNotIn("Prompt", json.dumps(review(CHAT)))
