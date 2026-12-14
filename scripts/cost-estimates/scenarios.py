"""Compare usage sizes by repricing only changed rows from a verified run."""

import csv
from decimal import Decimal as D
from tempfile import TemporaryDirectory

import batch
import publish
import sizing


def reprice(cases, catalog, *, as_of=None):
    # A single import across scenario variants. Resource IDs must remain unique.
    variants = {}
    for records in cases.values():
        for rec in records:
            if not sizing.usage_fields(rec["data"]):
                continue
            for size in sizing.FACTORS.keys() - {"M"}:
                data = sizing.resized(rec["data"], size)
                data["ResourceId"] = size + "/" + data["ResourceId"]
                variants[data["ResourceId"]] = {"data": data}
    if not variants:
        return {}
    with TemporaryDirectory() as tmp:
        job = {"scenarios": {"records": [variants[k] for k in sorted(variants)]}}
        result = batch.price(job, tmp, catalog, as_of=as_of)
        publish.check(result.parent.parent, job, catalog, as_of=as_of)
    return {key: r["result"]["totalMonthlyCost"] for key, r in variants.items()}


def usage_totals(cases, catalog, *, as_of=None):
    variants = reprice(cases, catalog, as_of=as_of)
    result = {}
    for case, records in cases.items():
        if not records:
            continue
        values = {}
        for size in sizing.FACTORS:
            amount = D(0)
            for rec in records:
                row = rec["data"]
                if size == "M" or not sizing.usage_fields(row):
                    amount += rec["result"]["totalMonthlyCost"]
                else:
                    amount += variants[size + "/" + row["ResourceId"]]
            values[size] = amount
        result[case] = values
    return result


def pilot_totals(*, as_of=batch.PILOT_DATE):
    # The pilot uses a different snapshot. Keep its allowance schedule separate.
    path = publish.ROOT / batch.PILOT / publish.DETAIL.parent
    with (path / "inventory.csv").open(encoding="utf-8", newline="") as stream:
        records = [{"data": row} for row in csv.DictReader(stream)]
    catalog = path / "retail.csv"
    with TemporaryDirectory() as tmp:
        job = {batch.PILOT: {"records": records}}
        result = batch.price(job, tmp, catalog, as_of=as_of)
        publish.check(result.parent.parent, job, catalog, as_of=as_of)
    totals = usage_totals({batch.PILOT: records}, catalog, as_of=as_of)[batch.PILOT]
    if tuple(publish.display(n, False) for n in publish.periods(totals["M"])) != tuple(
        str(n) for n in publish.pilot()["amount"]
    ):
        raise ValueError("Pilot baseline differs from its published estimate.")
    return totals, records


def compare(mapping, catalog, date, *, pilot_date=batch.PILOT_DATE):
    cases = {case: v["records"] for case, v in mapping.items()}
    totals = usage_totals(cases, catalog, as_of=date)
    totals[batch.PILOT], cases[batch.PILOT] = pilot_totals(as_of=pilot_date)
    summaries = {k: publish.summarize(k, v) for k, v in mapping.items()}
    summaries[batch.PILOT] = publish.pilot()
    rows = []
    for case, s in sorted(summaries.items()):
        values = totals.get(case, {})
        if list(values.values()) != sorted(values.values()):
            raise ValueError(f"Review nonmonotone prices for {case}.")
        scalable = sum(bool(sizing.usage_fields(r["data"])) for r in cases[case])
        row = dict(
            Path=case,
            Status=s["status"],
            Scope=s["scope"],
            Region=s["region"],
            TestInputs="Yes" if s["fixture"] else "No",
            Currency="USD",
            Snapshot=pilot_date if case == batch.PILOT else date,
            UsageRowsScaled=scalable,
        )
        for size in sizing.FACTORS:
            for label, value in zip(
                ("Day", "Month", "Year"), publish.periods(values.get(size)), strict=True
            ):
                row[f"{size}_{label}"] = publish.display(value, False)
        row["Details"] = (publish.ROOT / case / publish.DETAIL).relative_to(publish.ROOT).as_posix()
        rows.append(row)
    return rows
