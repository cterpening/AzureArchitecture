"""Model one month of enterprise share growth or Teamcenter security logs offline."""

import argparse
import csv
import json
import re
from datetime import date
from decimal import Decimal
from pathlib import Path

import sizing
from pilots import ingestion, replication
from rate_watch import normalize

OPTIONAL = Path(__file__).with_name("optional-rates.csv")
CATALOG = OPTIONAL.parents[2] / "catalog" / "cost-rates.csv"
ROUTE = "Cross Region Replication - US East to US West 2"
QUOTAS = {"10minutes": 100, "hourly": 100, "daily": 256}
BASES = ("measured", "illustrative")


def _rate(region, sku, meter):
    path = OPTIONAL if region == "eastus" else CATALOG
    with path.open(encoding="utf-8-sig", newline="") as source:
        rows = [
            normalize(r)
            for r in csv.DictReader(source, strict=True)
            if r["armRegionName"] == region and r["skuName"] == sku and r["meterName"] == meter
        ]
    if len(rows) != 1:
        raise ValueError(f"Expected one {region} {meter} rate.")
    row = rows[0]
    snapshot = date.fromisoformat(replication.SNAPSHOT)
    if not (
        row["serviceName"] == row["productName"] == "Azure NetApp Files"
        and row["unitOfMeasure"] == "1 GiB/Hour"
        and row["tierMinimumUnits"] == 0
        and row["unitPrice"] > 0
        and row["effectiveStartDate"].date() <= snapshot
        and (not row["effectiveEndDate"] or snapshot < row["effectiveEndDate"].date())
    ):
        raise ValueError(f"Verify {region} {meter} against the snapshot.")
    return row


def share(
    schedule,
    quota_gib,
    primary_free_gib,
    secondary_free_gib,
    baseline_gib,
    incremental_gib,
    resync_gib,
    *,
    basis,
):
    """Add one new volume per existing pool. Supply unassigned space before allocation."""
    if type(quota_gib) is not int or quota_gib not in QUOTAS.values():
        raise ValueError("Use the 100 or 256 GiB quota per site.")
    transfer = replication.estimate(
        "eastus-westus2",
        basis,
        schedule=schedule,
        baseline_gib=str(baseline_gib),
        incremental_gib=str(incremental_gib),
        resync_gib=str(resync_gib),
    )
    # Verify the route against the destination price. Both describe the same transfer.
    route = _rate("eastus", ROUTE, f"{ROUTE} {replication.METERS[schedule]}")
    if route["unitPrice"] != Decimal(transfer["usdPerUnit"]):
        raise ValueError("Reconcile the route and destination prices before estimating.")
    pools = {}
    growth = Decimal(0)
    for region, free in (("eastus", primary_free_gib), ("westus2", secondary_free_gib)):
        if type(free) is not int or not 0 <= free <= 2048 * 1024:
            raise ValueError("Supply available whole GiB in each existing pool before allocation.")
        rate = _rate(region, "Premium", "Premium Capacity")
        # Both supported quotas fit in a single 1 TiB pool increase.
        added = 0 if free >= quota_gib else 1024
        cost = added * 730 * rate["unitPrice"]
        pools[region] = {
            "freeGiB": free,
            "addedGiB": added,
            "meterId": rate["meterId"],
            "usdPerGiBHour": str(rate["unitPrice"]),
            "addedMonthlyUSD": str(cost),
        }
        growth += cost
    return {
        "scope": "Premium pool growth for 730 hours if needed at either site, plus replication only.",
        "basis": basis,
        "snapshot": replication.SNAPSHOT,
        "quotaGiBPerSite": quota_gib,
        "pools": pools,
        "poolExpansionUSD": str(growth),
        "routeMeterId": route["meterId"],
        "transfer": transfer,
        "monthlyUSD": format(growth + Decimal(transfer["incrementalMonthlyUSD"]), "f"),
    }


def share_example(schedule, primary_free_gib, secondary_free_gib):
    """Hold the pilot transfer quantities constant to isolate frequency and pool prices."""
    return share(
        schedule,
        QUOTAS[schedule],
        primary_free_gib,
        secondary_free_gib,
        40,
        15,
        "0.5",
        basis="illustrative",
    )


def teamcenter(workspace_region, billable_gb, prior_gb, *, basis):
    """Price the combined Analytics Logs from three NSGs with one shared allowance."""
    if basis not in BASES or any(
        not re.fullmatch(r"[0-9]{1,12}(?:\.[0-9]{1,9})?", str(v)) for v in (billable_gb, prior_gb)
    ):
        raise ValueError("Label the basis and supply nonnegative decimal GB for both inputs.")
    allowance, price = ingestion.price(workspace_region)
    gross, prior = Decimal(str(billable_gb)), Decimal(str(prior_gb))
    applied = min(gross, max(allowance - prior, 0))
    return {
        "scope": "Combined Teamcenter NSG Analytics log ingestion only.",
        "basis": basis,
        "snapshot": ingestion.SNAPSHOT,
        "region": workspace_region,
        "meterId": ingestion.METERS[workspace_region],
        "usdPerGB": str(price),
        "billableGB": format(gross, "f"),
        "priorSharedGB": str(prior),
        "allowanceUsedGB": str(applied),
        "monthlyUSD": format((gross - applied) * price, "f"),
    }


def teamcenter_example(size, prior_gb):
    """Assume the existing workspace shares the fixture's East US 2 region."""
    gb = format((10 * sizing.FACTORS[size]).normalize(), "f")
    return teamcenter("eastus2", gb, prior_gb, basis="illustrative")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    pair = modes.add_parser("share", help="New volumes in existing East US and West US 2 pools")
    pair.add_argument("--schedule", choices=replication.METERS, required=True)
    pair.add_argument("--quota-gib", type=int, choices=(100, 256), required=True)
    for site in ("primary", "secondary"):
        pair.add_argument(f"--{site}-free-gib", type=int, required=True)
    for phase in ("baseline", "incremental", "resync"):
        pair.add_argument(f"--{phase}-gib", required=True)
    logs = modes.add_parser("teamcenter", help="One month of combined NSG logs")
    logs.add_argument("--workspace-region", choices=ingestion.METERS, required=True)
    logs.add_argument("--billable-gb", required=True)
    logs.add_argument("--prior-gb", required=True)
    for mode in (pair, logs):
        mode.add_argument("--basis", choices=BASES, required=True)
    args = vars(parser.parse_args(argv))
    estimate = share if args.pop("mode") == "share" else teamcenter
    try:
        print(json.dumps(estimate(**args), indent=2))
    except (ValueError, KeyError, OSError, csv.Error, ArithmeticError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
