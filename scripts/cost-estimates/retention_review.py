"""Screen published Analytics example rows against the native Terraform workspace settings."""

import argparse
import csv
import io
from pathlib import Path

import inventory
import sizing
from pilots import retention

REPORT = Path(__file__).with_name("pilots") / "retention-review.csv"
WORKSPACE = "azurerm_log_analytics_workspace"


def _rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream, strict=True))


def check_settings(case, row, resources, gaps):
    """Check only homogeneous, matched workspaces. Never split pooled ingestion arbitrarily."""
    workspaces = [r for r in resources if r["type"] == WORKSPACE]
    expected = "+".join(r["address"] for r in workspaces)
    if case == "web/signalr-realtime":
        expected += "[0]"
    else:
        expected = case + "/" + expected
    periods = [r["attrs"].get("retention_in_days") for r in workspaces]
    if (
        not workspaces
        or any(address.startswith(WORKSPACE + ".") for address, _, _ in gaps)
        or row["ResourceId"] != expected
        or row["SkuOrTier"] != "Pay-As-You-Go"
        or row["Currency"] != "USD"
        or any(
            r["count"] != 1 or r["region"] != row["Region"] or r["attrs"].get("sku") != "PerGB2018"
            for r in workspaces
        )
        or any(type(days) is not int or not 30 <= days <= 730 for days in periods)
        or len(set(periods)) != 1
        or any(r["type"] == "azurerm_log_analytics_workspace_table" for r in resources)
    ):
        raise ValueError(f"Review {case} workspace mapping, plan and table settings.")
    return periods[0], workspaces


def screen():
    roots, _ = inventory.cases()
    results = []
    checked = 0
    for case in sorted(roots):
        path = inventory.ROOT / case / "examples/cost-estimate/inventory.csv"
        if not path.exists():
            continue
        logs = [r for r in _rows(path) if r["ServiceId"] == "Mgmt_LogAnalytics"]
        if not logs:
            continue
        if len(logs) != 1 or sizing.usage_fields(logs[0]) != ("IngestedGB",):
            raise ValueError(f"Review {case} log usage before resizing.")
        row = logs[0]
        folder = roots[case]
        resources, gaps, _, _ = inventory.extract(case, folder, inventory.parse(folder))
        days, workspaces = check_settings(case, row, resources, gaps)
        checked += 1
        if days <= 31:
            continue
        if len(workspaces) != 1:
            raise ValueError(f"Allocate retained data between workspaces in {case}.")
        region = row["Region"]
        price, meter = retention.rate(region)
        item = {
            "Path": case,
            "Source": f"{folder}/{workspaces[0]['file']}",
            "Region": region,
            "InteractiveDays": days,
            "ExampleMonthlyGB_M": row["IngestedGB"],
            "USDPerGBMonth": price,
            "MeterId": meter,
        }
        for size in sizing.FACTORS:
            gb = sizing.resized(row, size)["IngestedGB"]
            item[f"{size}_ExtraMonthlyUSD_31DaysIncluded"] = retention.estimate(
                region, gb, days, 31
            )["monthlyUSD"]
        item["M_ExtraMonthlyUSD_90DaysIncluded"] = retention.estimate(
            region, row["IngestedGB"], days, 90
        )["monthlyUSD"]
        results.append(item)
    if not results:
        raise ValueError("No extended retention rows found. Check published inventories.")
    return checked, results


def render(rows):
    stream = io.StringIO()
    writer = csv.DictWriter(stream, fieldnames=rows[0].keys(), lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Refresh the separate sensitivity CSV")
    args = parser.parse_args()
    checked, rows = screen()
    content = render(rows)
    if args.write:
        REPORT.write_text(content, encoding="utf-8", newline="\n")
    elif REPORT.read_text(encoding="utf-8") != content:
        parser.error("Retention review is stale. Review the differences before using --write.")
    print(f"{checked} log examples screened. {len(rows)} have retention above 31 days.")


if __name__ == "__main__":
    main()
