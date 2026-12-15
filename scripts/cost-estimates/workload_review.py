"""Prioritize missing inputs and replace one limited estimate with measured usage."""

import argparse
import csv
import io
import json
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import calculator_coverage as checks
import gap_report
import independent_prices
import publish
import sizing
from pilots import ingestion, retention

HERE = Path(__file__).resolve().parent
REPORT = publish.CAT / "cost-workload-review.csv"


def money(value):
    rounded = value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
    return str(rounded) if rounded else "0.00"


def index(path):
    rows = checks.read_csv(path)
    result = {r["Path"]: r for r in rows}
    if len(result) != len(rows):
        raise ValueError(f"Duplicate deployment in {path.name}")
    return result


def active():
    return {
        path: row
        for path, row in index(publish.CAT / "cost-estimates.csv").items()
        if row["Status"] == "Blocked" or row["Scope"] in gap_report.LIMITED
    }


def components(case):
    rows = checks.inventory(case["Path"])
    by_service = {row["ServiceId"]: row for row in rows}
    logs = by_service.get("Mgmt_LogAnalytics")
    if (
        not logs
        or logs["SkuOrTier"] != "Pay-As-You-Go"
        or len(rows) != len(by_service)
        or set(by_service) - {"Mgmt_LogAnalytics", "Security_KeyVault"}
        or any(r["Region"] != case["Region"] or r["Currency"] != "USD" for r in rows)
    ):
        raise ValueError("Expected one regional Analytics Logs example and at most one vault.")
    return logs, by_service.get("Security_KeyVault")


def review():
    """Rank by coverage and first evidence source. Costs are alternatives for one case."""
    plan = index(HERE / "evidence-plan.csv")
    extended = index(HERE / "pilots/retention-review.csv")
    scenarios = index(publish.CAT / "cost-scenarios.csv")
    catalog = independent_prices.Catalog()
    records = []
    for path, case in active().items():
        item = plan[path]
        record = {
            "Path": path,
            "Status": case["Status"],
            "Scope": case["Scope"],
            "Region": case["Region"],
            "TestInputs": case["TestInputs"],
            **{k: item[k] for k in ("PrimarySource", "Evidence", "Measure", "Unit")},
            "PublishedMUSD": case["PricedSubtotalMonth"],
            **{f"{size}_NoIngestionAllowanceUSD": "" for size in sizing.FACTORS},
            "ExtendedRetentionDays": "",
            "M_ExtraUSD_31DaysIncluded": "",
            "M_ExtraUSD_90DaysIncluded": "",
            "Details": case["Details"],
        }
        if case["Status"] == "Blocked":
            if record["PublishedMUSD"] or checks.inventory(path):
                raise ValueError(f"Unexpected blocked amount or inventory for {path}")
        else:
            logs, vault = components(case)
            allowance, price = ingestion.price(case["Region"])
            for size in sizing.FACTORS:
                gross = Decimal(sizing.resized(logs, size)["IngestedGB"])
                secrets = catalog.monthly(sizing.resized(vault, size)) if vault else 0
                base = max(gross - allowance, 0) * price + secrets
                if money(base) != scenarios[path][f"{size}_Month"]:
                    raise ValueError(f"Check the published ingestion allowance for {path} {size}")
                record[f"{size}_NoIngestionAllowanceUSD"] = money(gross * price + secrets)
            if path in extended:
                row = extended[path]
                record["ExtendedRetentionDays"] = row["InteractiveDays"]
                for days in (31, 90):
                    record[f"M_ExtraUSD_{days}DaysIncluded"] = row[
                        f"M_ExtraMonthlyUSD_{days}DaysIncluded"
                    ]
        records.append(record)
    return sorted(records, key=lambda r: (r["Status"], r["PrimarySource"], r["Path"]))


def measured(path, usage, prior_gb, days, included_days, secret_ops=None):
    case = active().get(path)
    if not case or case["Scope"] not in gap_report.LIMITED:
        raise ValueError("Choose a deployment limited to logs or secrets in the workload review.")
    _, vault = components(case)
    if vault and (type(secret_ops) is not int or secret_ops < 0):
        raise ValueError("Supply the monthly secret operation count for this vault.")
    if not vault and secret_ops is not None:
        raise ValueError("This inventory has no priced vault. Do not add secret operations.")
    logs = ingestion.estimate(prior_gb, usage=usage, region=case["Region"])
    return replacement(case, vault, logs, days, included_days, secret_ops)


def replacement(case, vault, logs, days, included_days, secret_ops):
    """Apply the same retention and vault assumptions to measured and modeled usage."""
    path = case["Path"]
    retained = retention.estimate(case["Region"], logs["billableGB"], days, included_days)
    total = Decimal(logs["monthlyUSD"]) + Decimal(retained["unroundedMonthlyUSD"])
    secrets = None
    if vault:
        secrets = independent_prices.Catalog().monthly(
            dict(vault, SecretOperations=str(secret_ops))
        )
        total += secrets
    amount = money(total)
    return {
        "path": path,
        "testInputs": case["TestInputs"],
        "month": logs["month"],
        "scope": "Replacement for the listed meters only, including modeled steady-state retention.",
        "ingestion": logs,
        "retention": retained,
        "secretOperations": secret_ops,
        "secretsUSD": None if secrets is None else format(secrets, "f"),
        "publishedMUSD": case["PricedSubtotalMonth"],
        "replacementMonthUSD": amount,
        "changeFromMUSD": money(Decimal(amount) - Decimal(case["PricedSubtotalMonth"])),
        "stillNeeded": index(HERE / "evidence-plan.csv")[path]["Measure"],
    }


def render():
    records = review()
    stream = io.StringIO()
    writer = csv.DictWriter(stream, fieldnames=list(records[0]), lineterminator="\n")
    writer.writeheader()
    writer.writerows(records)
    return stream.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("review", help="Regenerate the public list of remaining inputs")
    price = commands.add_parser("measure", help="Read one private, sanitized Analytics Logs export")
    price.add_argument("--case", required=True)
    price.add_argument("--usage", type=Path, required=True)
    price.add_argument("--prior-gb", required=True)
    price.add_argument("--days", type=int, required=True, help="Interactive retention days")
    price.add_argument("--included-days", type=int, choices=(31, 90), required=True)
    price.add_argument("--secret-ops", type=int)
    args = parser.parse_args()
    if args.action == "review":
        REPORT.write_text(render(), encoding="utf-8", newline="\n")
        return
    try:
        result = measured(
            args.case, args.usage, args.prior_gb, args.days, args.included_days, args.secret_ops
        )
    except (OSError, csv.Error, UnicodeError, ArithmeticError):
        parser.error("Check the sanitized monthly export and local price files.")
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
