"""Index recorded Azure Pricing Calculator comparisons across every published size."""

import csv
import json
import re
from collections import defaultdict
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import batch
import gap_report
import publish
import sizing

CHECKS = Path(__file__).with_name("calculator-checks.csv")
DIFFERENCES = CHECKS.with_name("calculator-differences.csv")
GUIDE = CHECKS.with_name("VALIDATION.md")
REPORT = publish.CAT / "cost-validation.csv"
LABELS = {"ResourceId", "ScenarioName", "Notes"}
SQL_STORAGE = {"Starter_SqlGPStorage", "Starter_SqlHyperscaleStorage"}
COMPUTE_COMPONENTS = {
    "Compute_VM",
    "Containers_AKS",
    "Starter_RegionalLoadBalancer",
    "Starter_PublicIPv4",
}
WAN_COMPONENTS = {
    "Starter_WanHub",
    "Starter_WanFirewallStandard",
    "Starter_DNSInbound",
    "Starter_DNSOutbound",
    "Starter_DNSRuleset",
    "Starter_PrivateEndpoint",
}


def read_csv(path, *, allow_empty=False):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        headers = reader.fieldnames or []
        rows = list(reader)
    if (
        not headers
        or (not rows and not allow_empty)
        or len(headers) != len(set(headers))
        or any(None in row or None in row.values() for row in rows)
    ):
        raise ValueError(f"Expected populated rows and distinct columns in {path}")
    return rows


def inventory(case):
    path = publish.ROOT / case / publish.DETAIL.parent / "inventory.csv"
    return read_csv(path) if path.exists() else []


def resource(row):
    # A resource may have several billing rows, e.g. compute and its SQL license.
    return re.sub(r"#\d+$", "", row["ResourceId"])


def signature(rows):
    """Compare all populated pricing inputs, keeping multi-row products together."""
    return tuple(
        sorted(
            tuple(sorted((k, v) for k, v in row.items() if k not in LABELS and v != ""))
            for row in rows
        )
    )


def billing_groups(rows, size):
    """Separate independently billed products on a shared Terraform address."""
    groups = defaultdict(list)
    for row in rows:
        groups[resource(row)].append(sizing.resized(row, size))
    for address, group in groups.items():
        services = {r["ServiceId"] for r in group}
        if "DB_SqlDatabase" in services and services & SQL_STORAGE:
            # Storage is itemized separately. Keep any SQL license with its compute.
            yield address, [r for r in group if r["ServiceId"] not in SQL_STORAGE]
            for row in group:
                if row["ServiceId"] in SQL_STORAGE:
                    yield row["ResourceId"], [row]
            continue
        independent = (
            services == {"Containers_ACR"}
            or services == {"Starter_TrafficMonitor", "Starter_TrafficMonitorHTTPS"}
            or (
                "Compute_VM" in services
                and all(s in COMPUTE_COMPONENTS or s.startswith("Starter_Disk") for s in services)
            )
            or services == WAN_COMPONENTS
        )
        if independent and len(group) > 1:
            for row in group:
                yield row["ResourceId"], [row]
        else:
            yield address, group


def pricing_region(group):
    regions = {
        row.get("Region") or row.get("TrafficZone") or row.get("BillingZone") for row in group
    }
    return " + ".join(sorted(regions))


def selection(sample, rows):
    services = sample["Service"].split(" + ")
    address = sample["Resource"]
    pilot = sample["Path"] == batch.PILOT
    prefix = "" if pilot else sample["Path"] + "/"
    matches = [
        (key, group)
        for key, group in billing_groups(rows, sample["Size"])
        if (not address or key == prefix + address)
        and sorted(r["ServiceId"] for r in group) == sorted(services)
        and pricing_region(group) == sample["Region"]
    ]
    if len(matches) != 1 or (
        not pilot and any(r["ScenarioName"] != sample["Path"] for r in matches[0][1])
    ):
        raise ValueError(f"Missing or ambiguous calculator selection for {sample}")
    key, selected = matches[0]
    # A free tier or rounding can hide changed usage in a price-only comparison.
    if [dict(fields) for fields in signature(selected)] != json.loads(sample["Inputs"]):
        raise ValueError(f"Recheck calculator inputs for {sample['Path']} {sample['Service']}")
    return key, selected


def selected_rows(sample, rows):
    return selection(sample, rows)[1]


def differences():
    by_inputs = {}
    for sample in read_csv(DIFFERENCES, allow_empty=True):
        inputs = signature(selected_rows(sample, inventory(sample["Path"])))
        if inputs in by_inputs:
            raise ValueError(f"Duplicate calculator discrepancy for {inputs}")
        by_inputs[inputs] = sample
    return by_inputs


def classified():
    cases = read_csv(publish.CAT / "cost-scenarios.csv")
    sources = {case["Path"]: inventory(case["Path"]) for case in cases}
    direct = {}
    for sample in read_csv(CHECKS):
        path, size = sample["Path"], sample["Size"]
        address, rows = selection(sample, sources[path])
        key = (path, size, address)
        if key in direct:
            raise ValueError(f"Duplicate calculator selection for {key}")
        direct[key] = signature(rows)
    observed = set(direct.values())
    different = differences()
    if observed.intersection(different):
        raise ValueError("A calculator discrepancy cannot also be a match")
    for case in cases:
        path = case["Path"]
        for size in sizing.FACTORS:
            entries = []
            for address, rows in billing_groups(sources[path], size):
                inputs = signature(rows)
                key = (path, size, address)
                if key in direct:
                    if direct.pop(key) != inputs:
                        raise ValueError(f"Calculator selection covers only part of {key}")
                    column = "Direct"
                elif inputs in different:
                    column = "Different"
                else:
                    column = "SameInputs" if inputs in observed else "RetailOnly"
                entries.append((column, address, rows))
            yield case, size, entries
    if direct:
        raise ValueError(f"Unmatched calculator observations {list(direct)}")


def component_sum(quotes, field, subtotal):
    """Sum the observed charge once per instance, only with complete period evidence."""
    if not quotes or not all(r[field] for r in quotes):
        return "", ""
    total = sum(Decimal(r[field]) for r in quotes)
    difference = total - Decimal(subtotal)
    # Each independent quote, plus the published subtotal, can round by half a cent.
    if abs(difference) > (len(quotes) + 1) * Decimal("0.005"):
        raise ValueError(f"Calculator charges exceed rounding tolerance for {field}: {difference}")
    return format(total, ".2f"), str(difference)


def coverage():
    observed = {signature(json.loads(r["Inputs"])): r for r in read_csv(CHECKS)}
    for case, size, entries in classified():
        columns = {"Direct": [], "SameInputs": [], "Different": [], "RetailOnly": []}
        for column, _, rows in entries:
            columns[column].extend(r["ServiceId"] for r in rows)
        quotes = []
        if not columns["Different"] and not columns["RetailOnly"]:
            quotes = [observed[signature(rows)] for _, _, rows in entries]
        month, month_gap = component_sum(quotes, "ComparableUSD", case[f"{size}_Month"])
        year, year_gap = component_sum(quotes, "ComparableAnnualUSD", case[f"{size}_Year"])
        yield {
            "Path": case["Path"],
            "Size": size,
            "Status": case["Status"],
            "Scope": case["Scope"],
            "MonthlyUSD": case[f"{size}_Month"],
            **{name + "Rows": str(len(ids)) for name, ids in columns.items()},
            **{name + "Services": " / ".join(sorted(ids)) for name, ids in columns.items()},
            "QuotedComponentsMonthUSD": month,
            "MonthRoundingDeltaUSD": month_gap,
            "QuotedComponentsYearUSD": year,
            "YearRoundingDeltaUSD": year_gap,
        }


def difference_summary(samples):
    """Compare individual quoted amounts, never totals across separate workloads."""
    monthly, annual = [], []
    annual_only = 0
    for sample in samples:
        retail = Decimal(sample["RetailUSD"])

        def gap(field, months):
            rounded = (retail * months).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
            return abs(Decimal(sample[field]) - rounded)

        monthly.append(gap("CalculatorUSD", 1))
        if sample["CalculatorAnnualUSD"]:
            annual.append(gap("CalculatorAnnualUSD", 12))
            if not monthly[-1] and annual[-1]:
                annual_only += 1
    if not monthly:
        return ""
    line = f"The largest absolute monthly difference per configuration is ${max(monthly):.2f}."
    if annual:
        line += (
            f" Checking annual quotes revealed {annual_only} discrepancies hidden by monthly "
            f"rounding. The largest annual difference is ${max(annual):.2f}."
        )
    return line


def summary(report, samples):
    """Summarize priced rows only. Keep unpriced deployments out of the denominator."""
    paths = {sample["Path"] for sample in samples}
    annual = sum(bool(sample["ComparableAnnualUSD"]) for sample in samples)
    # Direct and reused matches cover one configuration, however many times it occurs.
    inputs = defaultdict(set)
    for _, _, entries in classified():
        for column, _, rows in entries:
            key = "Matched" if column in ("Direct", "SameInputs") else column
            inputs[key].add(signature(rows))
    total = sum(len(group) for group in inputs.values())
    notes = []
    if inputs["Different"]:
        notes.extend([difference_summary(differences().values()), ""])
    if inputs["RetailOnly"]:
        limits = read_csv(CHECKS.with_name("calculator-limits.csv"), allow_empty=True)
        restricted = {signature(json.loads(row["Inputs"])) for row in limits}
        pending = inputs["RetailOnly"] - restricted
        remaining = f"{len(pending)} still need review." if pending else "All have been reviewed."
        notes.append(
            f"Of the retail-only configurations, {len(inputs['RetailOnly'] & restricted)} have "
            f"[documented calculator limitations](calculator-limits.csv). {remaining}"
        )
        notes.append("")
    priced_paths = {row["Path"] for row in report if row["MonthlyUSD"]}
    for period, label in (("Month", "monthly"), ("Year", "annual")):
        deltas = [
            Decimal(r[f"{period}RoundingDeltaUSD"])
            for r in report
            if r[f"QuotedComponents{period}USD"]
        ]
        if deltas:
            notes.append(
                f"Adding the displayed {label} charges reproduces the published subtotal "
                f"exactly in {deltas.count(0):,} of {len(deltas):,} fully compared cases. "
                f"The largest rounding difference is {publish.display(max(map(abs, deltas)))}."
            )
            notes.append("")
    incomplete = {
        row["Path"] for row in report if int(row["RetailOnlyRows"]) or int(row["DifferentRows"])
    }
    matched = priced_paths - incomplete
    limited = {row["Path"] for row in report if row["Scope"] in gap_report.LIMITED}
    lines = [
        (
            f"The [observations](calculator-checks.csv) record **{len(samples):,} matches "
            f"from {len(paths):,} deployments** in the "
            "[Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/). "
            f"All matches cover monthly charges. {annual:,} also have an observed annual amount."
        ),
        "",
        (
            f"Across all sizes, **{total:,} distinct billing configurations** include "
            f"{len(inputs['Matched']):,} matches, "
            f"{len(inputs['Different']):,} [differences](calculator-differences.csv) and "
            f"{len(inputs['RetailOnly']):,} [retail-only configurations](BACKLOG.md)."
        ),
        "",
        *notes,
        (
            f"Every priced row matches at all four sizes for **{len(matched):,} of "
            f"{len(priced_paths):,} deployments**. This includes {len(matched - limited):,} "
            f"of {len(priced_paths - limited):,} broader estimates and {len(matched & limited):,} "
            f"of {len(limited):,} estimates limited to logs or secrets."
        ),
        "",
        "| Size | Direct rows | Same inputs | Different | Retail only | Cases with a match | Cases with all priced rows matched |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ]
    for size in (*sizing.FACTORS, "All sizes"):
        priced = [
            r for r in report if r["MonthlyUSD"] and (r["Size"] == size or size == "All sizes")
        ]
        counts = [
            sum(int(r[column]) for r in priced)
            for column in ("DirectRows", "SameInputsRows", "DifferentRows", "RetailOnlyRows")
        ]
        any_match = sum(bool(int(r["DirectRows"]) + int(r["SameInputsRows"])) for r in priced)
        all_match = sum(r["RetailOnlyRows"] == r["DifferentRows"] == "0" for r in priced)
        cells = [
            size,
            *(f"{n:,}" for n in counts),
            *(f"{n:,} of {len(priced):,}" for n in (any_match, all_match)),
        ]
        lines.append("| " + " | ".join(cells) + " |")
    return "\n".join(lines)


def refresh_summary(guide, report):
    before, start, rest = guide.partition("<!-- calculator coverage -->")
    _, end, after = rest.partition("<!-- end calculator coverage -->")
    if not (start and end):
        raise ValueError("Missing calculator coverage markers")
    return before + start + "\n" + summary(report, read_csv(CHECKS)) + "\n" + end + after


if __name__ == "__main__":
    report = list(coverage())
    batch.write_csv(REPORT, report, list(report[0]))
    GUIDE.write_text(refresh_summary(GUIDE.read_text(encoding="utf-8"), report), encoding="utf-8")
