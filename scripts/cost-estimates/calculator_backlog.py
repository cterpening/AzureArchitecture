"""Group outstanding calculator comparisons by the exact inputs used for coverage."""

import json
from collections import Counter, defaultdict
from decimal import Decimal

import batch
import calculator_coverage as coverage
import independent_prices as prices
import publish
import sizing

REPORT = publish.CAT / "cost-calculator-backlog.csv"
FIELDS = [
    "Service",
    "Region",
    "MonthlyUSD",
    "RetailOnlyRows",
    *(size + "Rows" for size in sizing.FACTORS),
    "Deployments",
    "Resources",
    "Path",
    "Size",
    "Resource",
    "Inputs",
    "AffectedPaths",
]


def summarize(inputs, uses, amount):
    # A fixed charge may occur at all sizes. Prefer an M example when available.
    path, size, address = min(uses, key=lambda use: (use[1] != "M", use))
    paths = sorted({case for case, _, _ in uses})
    counts = Counter(s for _, s, _ in uses)
    rows = [dict(fields) for fields in inputs]
    return {
        "Service": " + ".join(sorted(r["ServiceId"] for r in rows)),
        "Region": coverage.pricing_region(rows),
        "MonthlyUSD": publish.display(amount, False),
        "RetailOnlyRows": str(len(uses) * len(rows)),
        **{s + "Rows": str(counts[s] * len(rows)) for s in sizing.FACTORS},
        "Deployments": str(len(paths)),
        "Resources": str(len({(case, addr) for case, _, addr in uses})),
        "Path": path,
        "Size": size,
        "Resource": address.removeprefix(path + "/"),
        "Inputs": json.dumps(rows, separators=(",", ":")),
        "AffectedPaths": " | ".join(paths),
    }


def backlog():
    catalogs = {pilot: prices.Catalog(pilot=pilot) for pilot in (False, True)}
    uses = defaultdict(list)
    amounts = {}
    for case, size, groups in coverage.classified():
        path = case["Path"]
        rates = catalogs[path == batch.PILOT]
        for column, address, rows in groups:
            if column != "RetailOnly":
                continue
            inputs = coverage.signature(rows)
            amount = sum(rates.monthly(row) for row in rows)
            if amounts.setdefault(inputs, amount) != amount:
                raise ValueError(
                    f"Conflicting prices for identical inputs at {path} {size} {address}"
                )
            uses[inputs].append((path, size, address))
    report = [summarize(key, group, amounts[key]) for key, group in uses.items()]
    return sorted(
        report,
        key=lambda r: (-int(r["RetailOnlyRows"]), -Decimal(r["MonthlyUSD"]), r["Inputs"]),
    )


if __name__ == "__main__":
    batch.write_csv(REPORT, backlog(), FIELDS)
