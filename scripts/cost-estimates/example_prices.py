"""Compare tracked native Terraform variable examples with published starter costs."""

import json
import subprocess
from collections import Counter, defaultdict
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import batch
import calculator_coverage as checks
import independent_prices
import inventory
import publish
import sizing

RATES = Path(__file__).with_name("example-rates.csv")
CHECKS = RATES.with_name("example-checks.csv")
REPORT = publish.CAT / "cost-terraform-examples.csv"
GUIDE = RATES.with_name("EXAMPLES.md")


def examples():
    """Only read tracked .example files directly in audited native roots."""
    roots, _ = inventory.cases()
    folders = {folder: case for case, folder in roots.items()}
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "*.tfvars.example"], cwd=inventory.ROOT
    )
    # Build each distinct profile separately. Named files replace the usual
    # example rather than inheriting its values as a second set of defaults.
    profiles = defaultdict(dict)
    for filename in tracked.decode("utf-8").split("\0"):
        folder, _, name = filename.rpartition("/")
        if folder in folders:
            case = folders[folder]
            if case == batch.PILOT or (inventory.ROOT / filename).is_symlink():
                raise ValueError(f"Review example pricing source {filename}")
            profiles[name][case] = inventory.extract(
                case, folder, inventory.parse(folder), example_override=name
            )
    result = {}
    for name, parsed in profiles.items():
        for case, job in batch.build(parsed, only=parsed.keys()).items():
            rows = [
                {k: str(v) for k, v in record["data"].items() if v not in ("", None)}
                for record in job["records"]
            ]
            result[(case, name)] = (job, rows)
    return result


def changed_services(default, rows):
    before, after = (Counter(checks.signature(records)) for records in (default, rows))
    changed = (before - after) + (after - before)
    return " + ".join(sorted({dict(fields)["ServiceId"] for fields in changed}))


def observations(examples):
    matches = {checks.signature(json.loads(r["Inputs"])): r for r in checks.read_csv(checks.CHECKS)}
    differences = checks.differences()
    for sample in checks.read_csv(CHECKS):
        _, rows = examples[sample["Path"], sample["Example"]]
        key = checks.signature(checks.selected_rows(sample, rows))
        if key in matches or key in differences:
            raise ValueError(f"Duplicate calculator evidence for {key}")
        matches[key] = sample
    return matches, differences


def verify_quote(amount, sample):
    for field, months in (("ComparableUSD", 1), ("ComparableAnnualUSD", 12)):
        if months == 12 and not sample[field]:
            continue
        expected = (
            (amount * months)
            .quantize(Decimal("1e-9"))
            .quantize(Decimal(".01"), rounding=ROUND_HALF_UP)
        )
        if expected != Decimal(sample[field]):
            raise ValueError(f"Recheck {sample['Service']} {sample['Region']} {field}")


def report(examples):
    baseline = {r["Path"]: r for r in checks.read_csv(publish.CAT / "cost-scenarios.csv")}
    catalog = independent_prices.Catalog(supplemental=RATES)
    matches, differences = observations(examples)
    for (case, name), (job, rows) in sorted(examples.items()):
        default = baseline[case]
        changed = changed_services(checks.inventory(case), rows)
        for size in sizing.FACTORS:
            counts = Counter()
            total = Decimal(0) if rows else None
            for _, group in checks.billing_groups(rows, size):
                amount = sum(catalog.monthly(row) for row in group)
                total += amount
                key = checks.signature(group)
                if key in matches:
                    verify_quote(amount, matches[key])
                    counts["matched"] += len(group)
                elif key in differences:
                    counts["different"] += len(group)
                else:
                    counts["retail"] += len(group)
            day, month, year = (publish.display(n, False) for n in publish.periods(total))
            yield {
                "Path": case,
                "Example": name,
                "Source": f"{job['folder']}/{name}",
                "Size": size,
                "DeploymentRegions": " + ".join(job["places"]),
                "TestInputs": "Yes" if any(k.startswith("tests/") for k in job["used"]) else "No",
                "Status": "Partial" if rows else "Blocked",
                "Snapshot": default["Snapshot"],
                "DefaultMonthlyUSD": default[f"{size}_Month"],
                "DailyUSD": day,
                "MonthlyUSD": month,
                "AnnualUSD": year,
                "PricedRows": str(len(rows)),
                "CalculatorMatchedRows": str(counts["matched"]),
                "CalculatorDifferentRows": str(counts["different"]),
                "RetailOnlyRows": str(counts["retail"]),
                "ChangedServices": changed,
                "MappingGaps": str(len(job["gaps"])),
                "Review": "Workspace default storage and blob versioning conflict with HNS. "
                "Excludes replacement storage, enabled compute instance, disk and load balancing."
                if case == "ai-ml/mlops-v2" and name == "terraform.tfvars.example"
                else "",
            }


def refresh_summary(text, results):
    before, start, rest = text.partition("<!-- example coverage -->")
    _, end, after = rest.partition("<!-- end example coverage -->")
    if not (start and end):
        raise ValueError("Missing example coverage markers")
    priced = [r for r in results if int(r["PricedRows"])]
    complete = sum(r["PricedRows"] == r["CalculatorMatchedRows"] for r in priced)
    matched, different, retail = (
        sum(int(r[k]) for r in priced)
        for k in ("CalculatorMatchedRows", "CalculatorDifferentRows", "RetailOnlyRows")
    )
    summary = (
        f"Across the examples, **{matched:,} rows match** the calculator, "
        f"{different:,} have known differences and {retail:,} have only retail checks. "
        f"Of {len(priced):,} priced combinations, {complete:,} have calculator matches for "
        f"every priced row. The remaining {len(results) - len(priced):,} combinations are blocked."
    )
    return before + start + "\n" + summary + "\n" + end + after


if __name__ == "__main__":
    results = list(report(examples()))
    batch.write_csv(REPORT, results, list(results[0]))
    GUIDE.write_text(refresh_summary(GUIDE.read_text(encoding="utf-8"), results), encoding="utf-8")
