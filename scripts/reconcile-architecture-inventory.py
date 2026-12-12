"""Reconcile the English Architecture Center Browse feed, Learn TOC and private catalog."""
import argparse
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from datetime import date
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys
import time
from urllib.parse import urljoin, urlsplit, urlunsplit

import requests
import yaml

ROOT = Path(__file__).resolve().parents[1]
INDEX = ROOT / "catalog/architecture-center-inventory.json"
DECISIONS = ROOT / "catalog/architecture-center-scope.json"
CATALOG = ROOT / "catalog/azure-architecture-catalog.yaml"
REVIEWS = ROOT / "catalog/architecture-scenario-reviews.json"
BASE = "https://learn.microsoft.com"
CENTER = BASE + "/en-us/azure/architecture/"
TOC = CENTER + "toc.json"
BROWSE = BASE + "/api/contentbrowser/search/architectures"
FIRST = BROWSE + "?locale=en-us&$top=30&$orderBy=last_modified%20desc&fuzzySearch=false"
ARCHITECTURE_TOPICS = {"reference-architecture", "example-scenario", "solution-idea"}
NAVIGATION_TOPICS = {"landing-page", "hub-page", "browse-hub"}


class Incomplete(ValueError):
    """Upstream evidence is too incomplete to compare inventories."""


def normalized(url, relative_to=CENTER):
    if url.startswith("/") and not url.startswith("//") and not re.match(r"/[a-z]{2}-[a-z]{2}/", url):
        url = "/en-us" + url
    parts = urlsplit(urljoin(relative_to, url))
    path = parts.path.rstrip("/") or "/"
    return urlunsplit((parts.scheme.lower(), parts.netloc.lower(), path, "", ""))


def in_center(url):
    return url == CENTER.rstrip("/") or url.startswith(CENTER)


def read_url(url):
    for attempt in range(3):
        try:
            response = requests.get(url, timeout=(10, 30), headers={"User-Agent": "architecture-catalog-coverage/1.0"})
            if response.status_code not in (429, 500, 502, 503, 504) or attempt == 2:
                return response
        except requests.RequestException:
            if attempt == 2:
                raise
        time.sleep(1 + 2 * attempt)


def read_json(url):
    response = read_url(url)
    response.raise_for_status()
    return response.json()


def fetch_browse(read=read_json):
    rows = {}
    seen = set()
    expected = None
    url = FIRST
    while url:
        if url in seen or urlsplit(url).netloc != "learn.microsoft.com" or urlsplit(url).path != urlsplit(BROWSE).path:
            raise Incomplete(f"Unexpected or repeated Browse next link {url}")
        seen.add(url)
        payload = read(url)
        total = payload.get("count")
        if isinstance(total, bool) or not isinstance(total, int) or total <= 0 or (expected is not None and total != expected):
            raise Incomplete("Missing, zero or changing Browse count")
        expected = total
        page = payload.get("results")
        if not isinstance(page, list) or not page:
            raise Incomplete("Missing or empty Browse page")
        for item in page:
            link = normalized(item["url"])
            if link in rows or item.get("locale") != "en-us" or not item.get("title") or not in_center(link):
                raise Incomplete(f"Duplicate or unexpected Browse record {link}")
            rows[link] = item["title"]
        next_link = payload.get("@nextLink")
        url = urljoin(BASE, next_link) if next_link else None
    if len(rows) != expected:
        raise Incomplete(f"Browse expected {expected} records, received {len(rows)}")
    return rows, len(seen)


def fetch_toc(read=read_json):
    payload = read(TOC)
    titles = {}
    external = {}
    count = 0

    def visit(nodes):
        nonlocal count
        for node in nodes:
            if "href" in node:
                count += 1
                link = normalized(node["href"])
                (titles if in_center(link) else external)[link] = node["toc_title"]
            if "children" in node:
                visit(node["children"])

    visit(payload["items"])
    expected = payload.get("metadata", {}).get("count_of_node_with_href")
    if count != expected or not titles:
        raise Incomplete(f"TOC expected {expected} links, received {count}")
    return titles, external, count


class DocumentHead(HTMLParser):
    def __init__(self):
        super().__init__()
        self.metadata = {}

    def handle_starttag(self, tag, attributes):
        attrs = dict(attributes)
        if tag == "link" and attrs.get("rel") == "canonical":
            self.metadata["canonical"] = attrs.get("href")
        if tag == "meta":
            key = attrs.get("name", attrs.get("property"))
            if key in ("ms.topic", "document_id", "og:title"):
                self.metadata[key] = attrs.get("content")


def resolve(url):
    try:
        response = read_url(url)
        if not response.ok:
            return {"http_status": response.status_code}
        parser = DocumentHead()
        parser.feed(response.text.split("</head>", 1)[0])
        meta = parser.metadata
        if not meta.get("canonical"):
            return {"http_status": response.status_code, "error": "missing canonical link"}
        return {"http_status": response.status_code, "canonical": normalized(meta["canonical"], response.url),
                "topic": meta.get("ms.topic"), "document_id": meta.get("document_id"),
                "title": meta.get("og:title")}
    except requests.RequestException as error:
        return {"http_status": None, "error": type(error).__name__}


def catalog_data():
    entries = yaml.safe_load(CATALOG.read_text(encoding="utf-8-sig"))["entries"]
    rows = {}
    for entry in entries:
        source = entry.get("source")
        if isinstance(source, dict):
            link, origin = source.get("article_url"), source.get("origin")
        else:
            link, origin = source or entry.get("source_url"), entry.get("origin")
        key = entry["id"]
        if key in rows:
            raise Incomplete(f"Duplicate catalog ID {key}")
        rows[key] = {"catalog_id": key, "path": entry["path"].rstrip("/"),
                     "origin": origin or "unspecified", "source": normalized(link) if link else None}
    return rows


def entry_points(path, *, allow_legacy=False):
    folder = ROOT / path
    tf_files = sorted(folder.glob("terraform/*.tf"))
    if not tf_files and allow_legacy:
        # Discovery also flags uncatalogued starters that still use the old layout.
        tf_files = sorted(folder.glob("*.tf"))
    tf_entry = next((file for file in tf_files if file.name == "main.tf"), next(iter(tf_files), None))
    bicep_entry = next((p for p in ("bicep/main.bicep", "main.bicep") if (folder / p).is_file()), None)
    return {language: f"{path}/{file}" if file else None for language, file in (
        ("terraform", tf_entry.relative_to(folder).as_posix() if tf_entry else None), ("bicep", bicep_entry))}


def uncatalogued(catalog):
    known = {row["path"] for row in catalog.values()}
    folders = []
    for category in ROOT.iterdir():
        if not category.is_dir() or category.name.startswith((".", "_")) or category.name in {
            "ADLC_Docs", "scripts", "catalog"
        }:
            continue
        for directory in category.glob("*/*" if category.name == "custom" else "*"):
            path = directory.relative_to(ROOT).as_posix()
            if path in known or not directory.is_dir():
                continue
            entries = entry_points(path, allow_legacy=True)
            fragments = [] if entries["bicep"] else sorted(
                file.relative_to(ROOT).as_posix()
                for folder in (directory, directory / "bicep") for file in folder.glob("*.bicep")
            )
            if not any(entries.values()) and not fragments:
                continue
            readme = directory / "README.md"
            body = readme.read_text(encoding="utf-8-sig", errors="replace") if readme.exists() else ""
            references = re.findall(r"https://learn\.microsoft\.com/(?:en-us/)?azure/architecture/[^)\s>]+", body)
            folders.append({"path": path, "entry_points": entries,
                            "readme_source_urls": sorted({normalized(u) for u in references}),
                            "bicep_fragments_without_entry": fragments})
    return sorted(folders, key=lambda row: row["path"])


def manifest(browse, pages, toc, external, occurrences, catalog, resolved, previous, decisions=None, extra_folders=()):
    decisions = decisions or {}
    scoped = decisions.get("architecture_concepts", [])
    matches = decisions.get("reviewed_sources", {})
    by_url = {}
    for link in sorted(set(browse) | set(toc)):
        record = resolved[link]
        url = record.get("canonical")
        if not url or not in_center(url) or not record.get("document_id") or not record.get("topic"):
            raise Incomplete(f"Missing official article metadata for {link}: {record}")
        item = by_url.setdefault(url, {"url": url, "title": record.get("title") or browse.get(link) or toc[link],
                                      "microsoft_topic": record["topic"], "microsoft_document_id": record["document_id"],
                                      "sources": [], "catalog_ids": []})
        for name, collection in (("browse", browse), ("toc", toc)):
            if link in collection and name not in item["sources"]:
                item["sources"].append(name)
        if url != link:
            item.setdefault("source_aliases", []).append(link)

    catalog_report = []
    for row in catalog.values():
        link = row["source"]
        item = dict(row, entry_points=entry_points(row["path"]))
        if row["origin"] == "custom":
            status = "custom"
            if link in by_url:
                by_url[link].setdefault("related_custom_ids", []).append(row["catalog_id"])
        elif not link:
            status = "source_unrecorded"
        elif urlsplit(link).netloc != "learn.microsoft.com":
            status = "outside_learn"
        else:
            result = resolved[link]
            canonical = result.get("canonical")
            if canonical:
                item["canonical_url"] = canonical
            if result.get("http_status") != 200 or not canonical:
                item["http_status"] = result.get("http_status")
                status = "source_not_found" if result.get("http_status") in (404, 410) else "source_unavailable"
            elif matches.get(row["catalog_id"], {}).get("canonical_url") == canonical:
                decision = matches[row["catalog_id"]]
                item["scope_note"] = decision["reason"]
                if decision["relationship"] == "external_reference":
                    status = "reviewed_external_reference"
                elif decision["relationship"] == "related_guidance":
                    status = "reviewed_guidance_reference"
                elif decision["relationship"] == "partial_variant" and canonical in by_url:
                    status = "reviewed_redirect_variant" if canonical != link else "source_matched"
                    by_url[canonical]["catalog_ids"].append(row["catalog_id"])
                    if decision.get("implementation_gaps"):
                        item["implementation_gaps"] = decision["implementation_gaps"]
                else:
                    status = "scope_mismatch"
                    if canonical in by_url:
                        by_url[canonical].setdefault("scope_mismatch_ids", []).append(row["catalog_id"])
            elif canonical != link:
                status = "redirect_review"
                if canonical in by_url:
                    by_url[canonical].setdefault("redirect_candidates", []).append(row["catalog_id"])
            elif canonical in by_url:
                status = "source_matched"
                by_url[canonical]["catalog_ids"].append(row["catalog_id"])
            else:
                status = "outside_current_inventory"
        review = decisions.get("unresolved_sources", {}).get(row["catalog_id"])
        if status == "source_not_found" and review and review["original_source"] == link:
            item["source_review"] = review
        item["source_status"] = status
        catalog_report.append(item)

    for folder in extra_folders:
        references = []
        for source in folder["readme_source_urls"]:
            result = resolved[source]
            target = result.get("canonical")
            references.append({"url": source, "http_status": result["http_status"], "canonical_url": target})
            if target in by_url:
                by_url[target].setdefault("uncatalogued_readme_references", []).append(folder["path"])
        folder["readme_sources"] = references
    aliases = defaultdict(list)
    for row in catalog_report:
        aliases[row["path"]].append(row["catalog_id"])
    prior = {row["url"]: row for row in (previous or {}).get("articles", [])}
    prior_id = {row["microsoft_document_id"]: row for row in prior.values()}
    catalog_paths = {r["catalog_id"]: r["entry_points"] for r in catalog_report}
    gaps = {r["catalog_id"]: r.get("implementation_gaps", {}) for r in catalog_report}
    stable_ids = set()
    for row in by_url.values():
        former = prior.get(row["url"], prior_id.get(row["microsoft_document_id"], {}))
        row["id"] = former.get("id", "aac-" + row["microsoft_document_id"])
        if row["id"] in stable_ids:
            raise Incomplete(f"Duplicate article ID {row['id']}")
        stable_ids.add(row["id"])
        related = decisions.get("related_starters", {}).get(row["url"][len(CENTER):])
        if related:
            row["related_starters_for_review"] = related
        topic = row["microsoft_topic"]
        row["kind"] = ("architecture" if topic in ARCHITECTURE_TOPICS or row["url"][len(CENTER):] in scoped else
                       "navigation" if topic in NAVIGATION_TOPICS else "guidance")
        assessment = decisions.get("scenario_reviews", {}).get(row["id"], {})
        if assessment.get("outcome") in {"assessment_guidance", "design_series_guidance"}:
            row["kind"] = "guidance"
            row["scope_note"] = assessment["assessment"]
        if row["kind"] == "architecture":
            source_ids = list(row["catalog_ids"])
            reviewed_languages = {}
            if assessment:
                row["scenario_review"] = assessment
                verified = assessment.get("verified_implementation")
                if verified:
                    cid = verified["catalog_id"]
                    if cid not in catalog or catalog[cid]["path"] not in assessment["candidate_paths"]:
                        raise Incomplete(f"Unknown reviewed starter for {row['id']}: {cid}")
                    for lang in ("terraform", "bicep"):
                        evidence = verified[lang]
                        for path in evidence:
                            file = (ROOT / path).resolve()
                            folder = (ROOT / catalog[cid]["path"]).resolve()
                            if not file.is_relative_to(folder) or not file.is_file():
                                raise Incomplete(f"Missing reviewed {lang} evidence for {cid}: {path}")
                        reviewed_languages[lang] = bool(evidence and catalog_paths[cid][lang])
                    if cid not in source_ids:
                        row["catalog_ids"].append(cid)
                    row["source_catalog_ids"] = source_ids
            row["implementation"] = "catalog_mapped" if row["catalog_ids"] else "planned"
            for language in ("terraform", "bicep"):
                present = any(catalog_paths[cid][language] and language not in gaps[cid] for cid in source_ids) or reviewed_languages.get(language)
                row[language] = "entry_present" if present else "planned"
        else:
            row["implementation"] = "guidance_mapped" if row["catalog_ids"] else "not_applicable"
    counts = {"browse_count": len(browse), "browse_pages": pages, "toc_href_occurrences": occurrences,
              "toc_distinct_internal_urls": len(toc), "toc_distinct_external_urls": len(external),
              "distinct_articles": len(by_url), "catalog_entries": len(catalog_report),
              "catalogued_folders": len(aliases), "uncatalogued_folders": len(extra_folders),
              "distinct_starter_folders": len(set(aliases) | {r["path"] for r in extra_folders}),
              "active_folders_with_entry_points": sum(any(r.values()) for r in {
                  row["path"]: row["entry_points"] for row in catalog_report}.values())
                  + sum(any(r["entry_points"].values()) for r in extra_folders),
              "by_kind": dict(sorted(Counter(r["kind"] for r in by_url.values()).items())),
              "browse_by_kind": dict(sorted(Counter(r["kind"] for r in by_url.values() if "browse" in r["sources"]).items())),
              "article_status": dict(sorted(Counter(r["implementation"] for r in by_url.values()).items())),
              "catalog_status": dict(sorted(Counter(r["source_status"] for r in catalog_report).items()))}
    return {"schema_version": 1, "retrieved": date.today().isoformat(), "locale": "en-us",
            "sources": {"browse": FIRST, "toc": TOC}, "counts": counts,
            "articles": sorted(by_url.values(), key=lambda r: r["url"]),
            "catalog": sorted(catalog_report, key=lambda r: r["catalog_id"]),
            "shared_catalog_paths": {p: sorted(ids) for p, ids in sorted(aliases.items()) if len(ids) > 1},
            "uncatalogued_starters": list(extra_folders), "external_toc_references": sorted(external)}


def coverage_table(data):
    counts = data["counts"]
    articles = [row for row in data["articles"] if row["kind"] == "architecture"]
    rows = {row["catalog_id"]: row for row in data["catalog"]}
    lines = [
        "# Architecture Center implementation coverage", "",
        f"On {data['retrieved']}, Microsoft Browse returned {counts['browse_count']} English cards across "
        f"{counts['browse_pages']} pages. The Architecture Center table of contents contained "
        f"{counts['toc_href_occurrences']} links, including repetitions. Together the indexes resolved to "
        f"{counts['distinct_articles']} distinct English Architecture Center pages. "
        f"The audit lists the {counts['toc_distinct_external_urls']} external TOC destinations separately.", "",
        f"The scope review identified **{len(articles)} architecture or implementation scenarios**. "
        f"Of these, **{counts['article_status'].get('catalog_mapped', 0)}** have an associated catalog starter and "
        f"**{counts['article_status'].get('planned', 0)}** need a confirmed implementation mapping. "
        "Each planned entry records the work required to confirm its scenario. Source-matched starters are shown "
        "by entry file, excluding documented scaffolds. Independently reviewed infrastructure subsets are credited only for languages with "
        "supporting code. Test links use current paths. At revisions preceding the Terraform directory migration, each starter kept its Terraform tests in its root `tests/` directory.", "",
        "The [private inventory](architecture-center-inventory.json) includes every article, its stable ID, "
        "both source indexes, guidance-only records, the catalog source resolution for every starter ID, "
        "and uncatalogued folders. [Reconciliation method and commands](site-coverage.md#private-architecture-center-inventory)", "",
        "Jump to the [articles with no matching starter](#articles-with-no-matching-starter) "
        "or the [review of existing starters](#implementation-comparisons).", "",
        "| Official architecture | Terraform | Bicep | Catalog starters |",
        "| --- | --- | --- | --- |"
    ]
    for row in sorted(articles, key=lambda r: r["title"].casefold()):
        title = row["title"].split(" - Azure Architecture Center")[0].replace("|", "\\|")
        starters = ", ".join(f"[{key}](../{rows[key]['path']}/)" for key in row["catalog_ids"])
        states = ["Entry present" if row[lang] == "entry_present" else "Planned" for lang in ("terraform", "bicep")]
        lines.append(f"| [{title}]({row['url']}) | {states[0]} | {states[1]} | {starters or '—'} |")
    assessed = [row for row in articles if "scenario_review" in row]
    unmatched = sorted((r for r in assessed if r["implementation"] == "planned"
                        and r["scenario_review"]["outcome"] == "no_matching_starter_found"),
                       key=lambda r: r["title"].casefold())
    lines.extend(["", "## Articles with no matching starter", "",
                  f"For these **{len(unmatched)} articles**, the repository review found no starter implementing "
                  "the workflow described by Microsoft. Each row records a proposed implementation or acceptance check."])
    if unmatched:
        lines.extend(["", "| Microsoft article | Missing workflow | Next implementation or acceptance check |", "| --- | --- | --- |"])
        for row in unmatched:
            title = row["title"].split(" - Azure Architecture Center")[0].replace("|", "\\|")
            review = row["scenario_review"]
            next_step = review.get("next_step", "Review the article and specify a representative workload test.")
            lines.append(f"| [{title}]({row['url']}) | {review['assessment']} | {next_step} |")
    comparisons = [r for r in assessed if r["scenario_review"]["outcome"] != "no_matching_starter_found"]
    if comparisons:
        lines.extend(["", "## Implementation comparisons", "",
                      "These articles have a candidate starter or a verified implementation. "
                      "An infrastructure subset identifies the features present in checked-in code. "
                      "It leaves the starter's historical source and origin intact. "
                      "[Machine-readable decisions](architecture-scenario-reviews.json), "
                      "[starter provenance](starter-provenance-review.json), "
                      "[quarterly changelog](quarterly-architecture-center-review.md)", "",
                      "| Microsoft article | Existing starter assessment | Comparison |",
                      "| --- | --- | --- |"])
        labels = {"verified_infrastructure_subset": "Verified infrastructure subset",
                  "related_only": "Related code", "no_matching_starter_found": "No matching starter found"}
        for row in comparisons:
            assessment = row["scenario_review"]
            candidates = ", ".join(f"[{path}](../{path}/)" for path in assessment["candidate_paths"])
            label = labels[assessment["outcome"]]
            title = row["title"].split(" - Azure Architecture Center")[0].replace("|", "\\|")
            comparison = assessment["assessment"]
            if row["implementation"] == "planned" and assessment.get("next_step"):
                comparison += " **Next check** " + assessment["next_step"]
            verification = assessment.get("verification")
            if verification:
                comparison += (f" The {verification['date']} review exercised "
                               f"[Terraform](../{verification['terraform_test']}) and "
                               f"[Bicep](../{verification['bicep_test']}) "
                               f"at `{verification['evidence_commit'][:8]}`.")
            lines.append(f"| [{title}]({row['url']}) | {label} {candidates} | {comparison} |")
    examples = sorted((row for row in assessed if row["implementation"] == "planned"
                       and row["scenario_review"].get("upstream_example")), key=lambda row: row["title"].casefold())
    if examples:
        lines.extend(["", "## Microsoft implementation examples for open scenarios", "",
                      f"Microsoft's articles link to upstream examples for these **{len(examples)} open scenarios**. "
                      "Each link pins a reviewed source file. Local implementation and testing are still required.", "",
                      "| Microsoft article | Upstream code and scope |", "| --- | --- |"])
        for row in examples:
            example = row["scenario_review"]["upstream_example"]
            title = row["title"].split(" - Azure Architecture Center")[0].replace("|", "\\|")
            lines.append(f"| [{title}]({row['url']}) | [{example['scope']}]({example['url']}) |")
    reviewed = [row for row in data["catalog"] if "source_review" in row]
    if reviewed:
        lines.extend(["", "## Historical sources with no verified replacement", "",
                      "The original Microsoft URLs returned HTTP 404 or 410. The pages below cover related subjects. "
                      "A confirmed replacement requires a redirect, matching Microsoft document identity, "
                      "or an explicit migration reference. These candidates receive no implementation credit.", "",
                      "| Catalog ID and historical source | Current Microsoft candidate | Scope comparison |",
                      "| --- | --- | --- |"])
        for row in reviewed:
            review = row["source_review"]
            candidate = f"[{review['candidate_title']}]({review['candidate_url']}) ({review['candidate_kind']})"
            if "candidate_alias" in review:
                candidate += f" · [Similar historical URL]({review['candidate_alias']})"
            lines.append(f"| [{row['catalog_id']}]({row['source']}) | {candidate} | {review['reason']} |")
    lines.extend(["", "## Starter folders without catalog IDs", ""])
    if data["uncatalogued_starters"]:
        lines.extend(["| Folder | Terraform | Bicep |", "| --- | --- | --- |"])
    else:
        lines.append("Every discovered starter folder has a catalog ID.")
    for row in data["uncatalogued_starters"]:
        links = [f"[Entry](../{path})" if path else "Missing" for path in row["entry_points"].values()]
        lines.append(f"| [{row['path']}](../{row['path']}/) | {links[0]} | {links[1]} |")
    lines.extend(["", "## Catalog IDs that share starter folders", "",
                  "| Folder | Catalog IDs |", "| --- | --- |"])
    for path, ids in data["shared_catalog_paths"].items():
        lines.append(f"| [{path}](../{path}/) | {', '.join(ids)} |")
    lines.extend(["", "## Missing catalogued entry files", ""])
    missing = [(row, lang) for row in data["catalog"] for lang, path in row["entry_points"].items() if not path]
    if missing:
        lines.extend(["| Catalog ID | Starter folder | Missing language |", "| --- | --- | --- |"])
        for row, lang in missing:
            lines.append(f"| {row['catalog_id']} | [{row['path']}](../{row['path']}/) | {lang} |")
    else:
        lines.append("Every catalogued starter folder has both a Terraform and a Bicep entry file.")
    return "\n".join(lines) + "\n"



def changes(old, new):
    articles = {r["id"]: r for r in old["articles"]}
    current = {r["id"]: r for r in new["articles"]}
    report = {}
    report["new_articles"] = [r["url"] for key, r in current.items() if key not in articles]
    report["absent_from_complete_indexes_review"] = [r["url"] for key, r in articles.items() if key not in current]
    report["moved_articles"] = [dict(old=articles[k]["url"], new=r["url"]) for k,r in current.items()
                                if k in articles and articles[k]["url"] != r["url"]]
    report["changed_articles"] = [r["url"] for k, r in current.items() if k in articles and articles[k] != r]
    report["catalog_source_attention"] = [r for r in new["catalog"] if r["source_status"] in ("source_unavailable", "source_not_found", "redirect_review", "scope_mismatch")]
    report["previously_mapped_files_now_missing"] = [
        {"catalog_id": r["catalog_id"], "language": lang, "path": path}
        for r in old["catalog"] for lang, path in r["entry_points"].items()
        if path and not (ROOT / path).is_file()
    ]
    report["missing_entry_points"] = [{"catalog_id": r["catalog_id"], "language": language}
                                      for r in new["catalog"] for language, path in r["entry_points"].items() if not path]
    report["uncatalogued_starters"] = new["uncatalogued_starters"]
    report["shared_catalog_paths"] = new["shared_catalog_paths"]
    report["missing_entry_points"].extend(
        {"path": row["path"], "language": lang} for row in new["uncatalogued_starters"]
        for lang, value in row["entry_points"].items() if not value
    )
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="replace the private inventory after a complete fetch")
    parser.add_argument("--report", type=Path, help="write a drift report; never alters the catalog")
    args = parser.parse_args()
    old = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.exists() else None
    try:
        browse, pages = fetch_browse()
        toc, external, occurrences = fetch_toc()
        catalog = catalog_data()
        extra = uncatalogued(catalog)
        referenced = {u for row in extra for u in row["readme_source_urls"]}
        urls = sorted(referenced | set(browse) | set(toc) | {r["source"] for r in catalog.values()
                      if r["origin"] != "custom" and r["source"] and urlsplit(r["source"]).netloc == "learn.microsoft.com"})
        with ThreadPoolExecutor(max_workers=10) as executor:
            resolved = dict(zip(urls, executor.map(resolve, urls)))
        decisions = json.loads(DECISIONS.read_text(encoding="utf-8"))
        decisions["scenario_reviews"] = json.loads(REVIEWS.read_text(encoding="utf-8"))["articles"]
        data = manifest(browse, pages, toc, external, occurrences, catalog, resolved, old, decisions, extra)
        report = {"status": "complete", "counts": data["counts"], **(changes(old, data) if old else {})}
        if args.write:
            tmp = INDEX.with_suffix(".tmp")
            tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            tmp.replace(INDEX)
            INDEX.with_name("architecture-center-coverage.md").write_text(coverage_table(data), encoding="utf-8")
    except (requests.RequestException, KeyError, ValueError, TypeError) as error:
        report = {"status": "incomplete", "error": str(error)}
    if args.report:
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(report.get("counts", report))
    return 0 if report["status"] == "complete" else 1


if __name__ == "__main__":
    sys.exit(main())
