"""Index recorded Azure Pricing Calculator comparisons across every published size."""

import csv
import json
import re
from collections import defaultdict
from pathlib import Path

import batch
import publish
import sizing

CHECKS = Path(__file__).with_name("calculator-checks.csv")
REPORT = publish.CAT / "cost-validation.csv"
LABELS = {"ResourceId", "ScenarioName", "Notes"}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        headers = reader.fieldnames or []
        rows = list(reader)
    if (
        not rows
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


def selected_rows(sample, rows):
    services = sample["Service"].split(" + ")
    address = sample["Resource"]
    selected = [
        sizing.resized(row, sample["Size"])
        for row in rows
        if row["ServiceId"] in services
        and (row.get("Region") or row.get("TrafficZone") or row.get("BillingZone"))
        == sample["Region"]
        and (not address or resource(row) == f"{sample['Path']}/{address}")
    ]
    if (
        sorted(r["ServiceId"] for r in selected) != sorted(services)
        or len({resource(r) for r in selected}) != 1
        or any(r["ScenarioName"] != sample["Path"] for r in selected)
    ):
        raise ValueError(f"Missing or ambiguous calculator selection for {sample}")
    # A free tier or rounding can hide changed usage in a price-only comparison.
    if [dict(fields) for fields in signature(selected)] != json.loads(sample["Inputs"]):
        raise ValueError(f"Recheck calculator inputs for {sample['Path']} {sample['Service']}")
    return selected


def coverage():
    cases = read_csv(publish.CAT / "cost-scenarios.csv")
    sources = {case["Path"]: inventory(case["Path"]) for case in cases}
    direct = {}
    for sample in read_csv(CHECKS):
        path, size = sample["Path"], sample["Size"]
        rows = selected_rows(sample, sources[path])
        key = (path, size, resource(rows[0]))
        if key in direct:
            raise ValueError(f"Duplicate calculator selection for {key}")
        direct[key] = signature(rows)
    observed = set(direct.values())
    for case in cases:
        path = case["Path"]
        for size in sizing.FACTORS:
            groups = defaultdict(list)
            for row in sources[path]:
                groups[resource(row)].append(sizing.resized(row, size))
            columns = {"Direct": [], "SameInputs": [], "RetailOnly": []}
            for address, rows in groups.items():
                inputs = signature(rows)
                key = (path, size, address)
                if key in direct:
                    if direct.pop(key) != inputs:
                        raise ValueError(f"Calculator selection covers only part of {key}")
                    column = "Direct"
                else:
                    column = "SameInputs" if inputs in observed else "RetailOnly"
                columns[column].extend(r["ServiceId"] for r in rows)
            yield {
                "Path": path,
                "Size": size,
                "Status": case["Status"],
                "Scope": case["Scope"],
                "MonthlyUSD": case[f"{size}_Month"],
                **{name + "Rows": str(len(ids)) for name, ids in columns.items()},
                **{name + "Services": " / ".join(sorted(ids)) for name, ids in columns.items()},
            }
    if direct:
        raise ValueError(f"Unmatched calculator observations {list(direct)}")


if __name__ == "__main__":
    report = list(coverage())
    batch.write_csv(REPORT, report, list(report[0]))
