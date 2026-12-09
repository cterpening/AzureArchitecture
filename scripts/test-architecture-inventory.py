"""Offline regression fixtures for the two published indexes and catalog matching."""
import importlib.util
from pathlib import Path
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("inventory", Path(__file__).with_name("reconcile-architecture-inventory.py"))
inventory = importlib.util.module_from_spec(spec)
spec.loader.exec_module(inventory)


def card(path):
    return {"url": "/azure/architecture/" + path, "locale": "en-us", "title": path}


class InventoryTests(unittest.TestCase):
    def test_browse_requires_complete_distinct_pages(self):
        next_link = "/api/contentbrowser/search/architectures?$skip=1"
        first = {"count": 2, "results": [card("one")], "@nextLink": next_link}
        last = {"count": 2, "results": [card("two")]}
        fetch = lambda url: first if url == inventory.FIRST else last
        self.assertEqual(inventory.fetch_browse(fetch)[1], 2)
        for broken in [{"count": 2, "results": []}, {"count": 3, "results": [card("two")]},
                       {"count": 2, "results": [card("one")]}]:
            with self.subTest(broken=broken), self.assertRaises(inventory.Incomplete):
                inventory.fetch_browse(lambda url: first if url == inventory.FIRST else broken)
        with self.assertRaises(inventory.Incomplete):
            inventory.fetch_browse(lambda url: {"count": 2, "results": [card("one")]})

    def test_toc_counts_repeated_links_and_excludes_external_targets(self):
        link = {"href": "patterns/a", "toc_title": "Pattern A"}
        data = {"items": [link, {"children": [link, {"href": "/azure/aks/a", "toc_title": "AKS"}]}],
                "metadata": {"count_of_node_with_href": 3}}
        internal, external, count = inventory.fetch_toc(lambda url: data)
        self.assertEqual((len(internal), len(external), count), (1, 1, 3))
        data["metadata"]["count_of_node_with_href"] = 4
        with self.assertRaises(inventory.Incomplete):
            inventory.fetch_toc(lambda url: data)

    def test_custom_and_redirected_sources_are_not_confirmed_implementations(self):
        arch = inventory.CENTER + "example-scenario/a"
        guide = inventory.CENTER + "patterns/b"
        old = inventory.CENTER + "example-scenario/old"
        docs = {url: {"canonical": url, "document_id": str(i), "topic": topic, "http_status": 200}
                for i, (url, topic) in enumerate(((arch, "example-scenario"), (guide, "design-pattern")))}
        docs[old] = docs[arch]
        catalog = {k: {"catalog_id": k, "path": "nonexistent", "origin": origin, "source": url}
                   for k, origin, url in [("custom", "custom", arch), ("moved", "azure-architecture-center", old)]}
        data = inventory.manifest({arch: "Example A"}, 1, {arch: "A", guide: "B"}, {}, 2, catalog, docs, None)
        rows = {r["url"]: r for r in data["articles"]}
        self.assertEqual(rows[arch]["implementation"], "planned")
        self.assertEqual(rows[arch]["redirect_candidates"], ["moved"])
        self.assertEqual(rows[arch]["sources"], ["browse", "toc"])
        self.assertEqual(rows[guide]["implementation"], "not_applicable")
        self.assertEqual(data["counts"]["catalog_status"], {"custom": 1, "redirect_review": 1})

    def test_assessment_guidance_keeps_official_topic_and_stable_id(self):
        url = inventory.CENTER + "solution-ideas/articles/assessment"
        docs = {url: {"canonical": url, "document_id": "test", "topic": "solution-idea", "http_status": 200}}
        assessment = {"outcome": "assessment_guidance", "assessment": "Diagram existing systems."}
        reviewed = {"scenario_reviews": {"aac-test": assessment}}
        before = inventory.manifest({url: "A"}, 1, {url: "A"}, {}, 1, {}, docs, None)
        data = inventory.manifest({url: "A"}, 1, {url: "A"}, {}, 1, {}, docs, before, reviewed)
        row, = data["articles"]
        self.assertEqual(before["articles"][0]["kind"], "architecture")
        self.assertEqual((row["id"], row["microsoft_topic"], row["kind"], row["implementation"]),
                         ("aac-test", "solution-idea", "guidance", "not_applicable"))
        self.assertEqual(row["scope_note"], assessment["assessment"])
        self.assertNotIn("terraform", row)
        self.assertNotIn("bicep", row)

    def test_missing_source_candidate_does_not_map_an_article(self):
        current = inventory.CENTER + "example-scenario/current"
        missing = inventory.CENTER + "example-scenario/old"
        catalog = {"starter": {"catalog_id": "starter", "path": "nonexistent",
                               "origin": "azure-architecture-center", "source": missing}}
        docs = {missing: {"http_status": 404}, current: {"http_status": 200, "canonical": current,
                                                        "document_id": "abc", "topic": "example-scenario"}}
        review = {"original_source": missing, "candidate_url": current}
        decisions = {"unresolved_sources": {"starter": review}}
        def run():
            return inventory.manifest({current: "Example"}, 1, {current: "Example"}, {}, 1,
                                      catalog, docs, None, decisions)
        report = run()
        self.assertEqual(report["catalog"][0]["source_status"], "source_not_found")
        self.assertEqual(report["catalog"][0]["source_review"], review)
        self.assertEqual(report["articles"][0]["implementation"], "planned")
        review["original_source"] = inventory.CENTER + "a-different-original-url"
        self.assertNotIn("source_review", run()["catalog"][0])
        review["original_source"] = missing
        docs[missing] = docs[current]
        recovered = run()["catalog"][0]
        self.assertEqual(recovered["source_status"], "redirect_review")
        self.assertNotIn("source_review", recovered)

    def test_partial_fetch_preserves_inventory_and_suppresses_removals(self):
        with tempfile.TemporaryDirectory() as directory:
            index = Path(directory) / "inventory.json"
            report = Path(directory) / "report.json"
            index.write_text('{"articles":[]}', encoding="utf-8")
            with patch.object(inventory, "INDEX", index), patch.object(
                inventory, "fetch_browse", side_effect=inventory.Incomplete("partial pagination")
            ), patch.object(sys, "argv", ["audit", "--write", "--report", str(report)]):
                self.assertEqual(inventory.main(), 1)
            self.assertEqual(index.read_text(encoding="utf-8"), '{"articles":[]}')
            self.assertEqual(json.loads(report.read_text())["status"], "incomplete")
            self.assertNotIn("absent_from_complete_indexes_review", json.loads(report.read_text()))

    def test_scenario_review_language_and_origin_are_independent(self):
        records = json.loads(inventory.REVIEWS.read_text(encoding="utf-8"))
        self.assertEqual(len(records["articles"]), records["baseline_scenarios_reviewed"])
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        reviewed = {row["id"]: row for row in data["articles"] if "scenario_review" in row}
        current = {row["id"] for row in data["articles"] if row["kind"] == "architecture"}
        self.assertEqual(set(reviewed), current.intersection(records["articles"]))
        for key, row in reviewed.items():
            assessment = records["articles"][key]
            self.assertEqual(assessment, row["scenario_review"])
            verified = assessment.get("verified_implementation")
            if verified:
                self.assertIn(verified["catalog_id"], row["catalog_ids"])
                for lang in ("terraform", "bicep"):
                    self.assertTrue(all((inventory.ROOT / file).is_file() for file in verified[lang]))
                    if proof := assessment.get("verification"):
                        test = (inventory.ROOT / proof[f"{lang}_test"]).resolve()
                        self.assertTrue(test.is_file() and any(test.is_relative_to((inventory.ROOT / p).resolve())
                                                            for p in assessment["candidate_paths"]))
                        self.assertRegex(proof["evidence_commit"], r"^[0-9a-f]{40}$")

    def test_verified_subset_requires_language_specific_evidence(self):
        url = inventory.CENTER + "example-scenario/test"
        old_url = inventory.CENTER + "old-source"
        docs = {url: {"canonical": url, "document_id": "test", "topic": "example-scenario", "http_status": 200},
                old_url: {"http_status": 404}}
        catalog = {"case": {"catalog_id": "case", "path": "network/case", "origin": "unspecified",
                            "source": old_url}}
        proof = {"catalog_id": "case", "terraform": ["network/case/terraform/main.tf"], "bicep": []}
        assessment = {"candidate_paths": ["network/case"], "verified_implementation": proof}
        with tempfile.TemporaryDirectory() as tmp, patch.object(inventory, "ROOT", Path(tmp)):
            folder = Path(tmp) / "network/case"
            (folder / "terraform").mkdir(parents=True)
            (folder / "terraform/main.tf").write_text("", encoding="utf-8")
            (folder / "main.bicep").write_text("", encoding="utf-8")
            def run():
                return inventory.manifest({url: "A"}, 1, {url: "A"}, {}, 1, catalog, docs, None,
                                          {"scenario_reviews": {"aac-test": assessment}})
            data = run()
            row = data["articles"][0]
            self.assertEqual((row["terraform"], row["bicep"]), ("entry_present", "planned"))
            self.assertEqual(row["source_catalog_ids"], [])
            self.assertEqual(data["catalog"][0]["source_status"], "source_not_found")
            (folder / "terraform/main.tf").unlink()
            with self.assertRaises(inventory.Incomplete):
                run()

    def test_scaffold_gap_on_a_source_match(self):
        url = inventory.CENTER + "example-scenario/test"
        docs = {url: {"canonical": url, "document_id": "test", "topic": "example-scenario", "http_status": 200}}
        catalog = {"s": {"catalog_id": "s", "path": "sample", "origin": "azure-architecture-center", "source": url}}
        decision = {"relationship": "partial_variant", "canonical_url": url, "reason": "Terraform implements the app.",
                    "implementation_gaps": {"bicep": "Resource group only."}}
        with patch.object(inventory, "entry_points", return_value={"terraform": "sample/a.tf", "bicep": "sample/main.bicep"}):
            result = inventory.manifest({url: "A"}, 1, {url: "A"}, {}, 1, catalog, docs, None,
                                        {"reviewed_sources": {"s": decision}})
        article, = result["articles"]
        self.assertEqual((article["implementation"], article["terraform"], article["bicep"]),
                         ("catalog_mapped", "entry_present", "planned"))
        self.assertTrue(result["catalog"][0]["entry_points"]["bicep"])

    def test_catalog_preserves_reviewed_sources_and_separate_fallbacks(self):
        review = json.loads(inventory.INDEX.with_name("starter-provenance-review.json").read_text(encoding="utf-8"))
        catalog = inventory.catalog_data()
        for key, evidence in review["starters"].items():
            with self.subTest(catalog_id=key):
                row = catalog[key]
                self.assertEqual(row["path"], evidence["path"])
                if evidence["disposition"] == "repository_custom":
                    self.assertEqual(row["origin"], "custom")
                    continue
                original = evidence["recorded_primary_source"]
                expected = evidence.get("catalog_reference", original)
                self.assertEqual(row["source"], inventory.normalized(expected))
                if "citation_evidence" in evidence:
                    self.assertEqual(original, evidence["citation_evidence"]["cited_url"])
                if evidence["disposition"] == "documented_reference_after_unavailable_source":
                    self.assertEqual(evidence["citation_evidence"]["http_status"], 404)
                    self.assertEqual(expected, evidence["assessment_evidence"]["source"])
                    self.assertNotEqual(original, expected)

    def test_checked_in_coverage_is_consistent(self):
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        ids = {r["id"] for r in data["articles"]}
        self.assertEqual(len(ids), data["counts"]["distinct_articles"])
        self.assertEqual(len(data["articles"]), len(ids))
        self.assertEqual(len(data["catalog"]), data["counts"]["catalog_entries"])
        catalog = {r["catalog_id"]: r for r in data["catalog"]}
        for row in catalog.values():
            self.assertEqual(row["entry_points"], inventory.entry_points(row["path"]), row["catalog_id"])
        for r in data["articles"]:
            self.assertTrue(set(r["catalog_ids"]) <= catalog.keys())
            if r["kind"] == "architecture":
                for lang in ("terraform", "bicep"):
                    source_ids = r.get("source_catalog_ids", r["catalog_ids"])
                    found = any(catalog[k]["entry_points"][lang] and lang not in catalog[k].get("implementation_gaps", {})
                                for k in source_ids)
                    subset = r.get("scenario_review", {}).get("verified_implementation", {})
                    if subset.get(lang):
                        found = bool(catalog[subset["catalog_id"]]["entry_points"][lang]) or found
                    self.assertEqual(r[lang], "entry_present" if found else "planned")
        self.assertEqual(inventory.coverage_table(data), inventory.INDEX.with_name(
            "architecture-center-coverage.md").read_text(encoding="utf-8"))

    def test_upstream_examples_are_pinned_and_list_only_open_scenarios(self):
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        rows = [r for r in data["articles"] if r.get("scenario_review", {}).get("upstream_example")]
        self.assertTrue(rows)
        for row in rows:
            url = row["scenario_review"]["upstream_example"]["url"]
            self.assertRegex(url, r"^https://github\.com/[^/]+/[^/]+/blob/[0-9a-f]{40}/.+$")
        section = inventory.coverage_table(data).split("## Microsoft implementation examples for open scenarios\n")[1]
        table = section.split("\n## ", 1)[0]
        expected = [r["scenario_review"]["upstream_example"]["url"] for r in rows if r["implementation"] == "planned"]
        actual = [line.rsplit("](", 1)[1].split(")", 1)[0] for line in table.splitlines() if line.startswith("| [")]
        self.assertCountEqual(actual, expected)

    def test_no_matching_starter_list_contains_only_current_unmatched_articles(self):
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        expected = {r["url"] for r in data["articles"] if r["kind"] == "architecture"
                    and r["implementation"] == "planned"
                    and r.get("scenario_review", {}).get("outcome") == "no_matching_starter_found"}
        section = inventory.coverage_table(data).split("## Articles with no matching starter\n", 1)[1]
        table = section.split("\n## ", 1)[0]
        links = [line.split("](", 1)[1].split(")", 1)[0] for line in table.splitlines() if line.startswith("| [")]
        self.assertCountEqual(links, expected)
        self.assertIn(f"**{len(expected)} articles**", table)
        for row in data["articles"]:
            if row["url"] in expected:
                self.assertIn(row["scenario_review"]["next_step"], table)

    def test_each_open_architecture_has_an_acceptance_check(self):
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        report = inventory.coverage_table(data)
        for row in data["articles"]:
            if row["implementation"] == "planned":
                with self.subTest(article=row["id"]):
                    next_step = row["scenario_review"]["next_step"]
                    self.assertTrue(next_step.strip())
                    self.assertIn(next_step, report)

    def test_data_factory_series_preserves_its_three_child_architectures(self):
        data = json.loads(inventory.INDEX.read_text(encoding="utf-8"))
        rows = {r["url"].rsplit("/", 1)[-1]: r for r in data["articles"] if "data-factory" in r["url"]}
        series = rows["azure-data-factory-on-azure-landing-zones-index"]
        self.assertEqual((series["kind"], series["implementation"]), ("guidance", "not_applicable"))
        for slug in ("azure-data-factory-on-azure-landing-zones-baseline",
                     "azure-data-factory-enterprise-hardened", "azure-data-factory-mission-critical"):
            self.assertEqual(rows[slug]["kind"], "architecture")


if __name__ == "__main__":
    unittest.main()
