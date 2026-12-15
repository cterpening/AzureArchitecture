"""Publish per-root partial estimates and a comparison from one verified estimator run."""

import argparse
import csv
import json
import os
import re
from collections import Counter, defaultdict
from datetime import date as calendar_date
from decimal import ROUND_HALF_UP
from decimal import Decimal as D
from pathlib import Path

from batch import PILOT, PILOT_DATE, build, price, write_csv
from inventory import ROOT, cases

CAT = ROOT / "catalog"
DETAIL = Path("examples/cost-estimate/README.md")
START = "<!-- starter-cost:start -->"
END = "<!-- starter-cost:end -->"
PRICE_FIELDS = (
    "serviceName armRegionName currencyCode type productName skuName armSkuName "
    "meterName unitOfMeasure tierMinimumUnits unitPrice meterId productId skuId "
    "effectiveStartDate effectiveEndDate"
).split()


def display(amount, symbol=True):
    if amount is None:
        return "—" if symbol else ""
    places = ".000001" if 0 < amount < D(".005") else ".01"
    rounded = amount.quantize(D("0.000000001")).quantize(D(places), rounding=ROUND_HALF_UP)
    return f"${rounded:,f}" if symbol else str(rounded)


def periods(value):
    return (value * 12 / 365, value, value * 12) if value is not None else (None, None, None)


def figures(values, bold=False):
    return " | ".join(("**" + display(n) + "**") if bold else display(n) for n in values)


def link(folder, path):
    return Path(os.path.relpath(path, folder)).as_posix()


def update_page(path, content):
    if path.exists() and path.read_text(encoding="utf-8") == content:
        return
    path.parent.mkdir(exist_ok=True, parents=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def readme(path, section):
    if not path.exists():
        return
    old = path.read_bytes().decode("utf-8")
    eol = "\r\n" if "\r\n" in old else "\n"
    body = old.replace("\r\n", "\n")
    block = START + "\n" + section + "\n" + END
    if START in body:
        if body.count(START) != 1 or body.count(END) != 1:
            raise ValueError(path)
        body = body.split(START)[0] + block + body.split(END)[1]
    else:
        title = re.search(
            r"(?im)^## (?:cost considerations|costs|cost optimization|cost estimate) *$", body
        )
        if title:
            body = body[: title.end()] + "\n\n" + block + "\n" + body[title.end() :]
        else:
            body = body.rstrip() + "\n\n## Cost estimate\n\n" + block + "\n"
    body = body.replace("\n", eol)
    if body != old:
        path.write_bytes(body.encode("utf-8"))


def rates(path):
    if path.suffix.lower() == ".json":
        from azure_cost_est.pricing.client import unique_price_object

        records = json.loads(
            path.read_text(encoding="utf-8-sig"),
            parse_float=D,
            object_pairs_hook=unique_price_object,
        )
        if isinstance(records, dict):
            if records.get("NextPageLink") or records.get("nextPageLink"):
                raise ValueError("Combine all retail pages before publishing.")
            records = records.get("Items")
        if not isinstance(records, list):
            raise ValueError("Expected a retail array or an Items object.")
        return records
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def identity(r):
    return tuple(r[key] for key in ("productName", "skuName", "meterName", "unitOfMeasure"))


def rate_key(r):
    return (
        r["armRegionName"].lower(),
        r["serviceName"],
        *identity(r),
        r["meterId"],
        D(str(r["tierMinimumUnits"])),
    )


def snapshot_rates(rate_source, as_of):
    from azure_cost_est.pricing.catalog import catalog_item
    from azure_cost_est.pricing.client import effective_prices, pricing_instant

    catalog = rates(rate_source)
    if as_of is None:
        return catalog
    # Select whole revisions exactly as the offline estimator does. An older
    # schedule can remain open even after its replacement becomes effective.
    items = []
    for rate in catalog:
        if not isinstance(rate, dict):
            raise TypeError("Expected a retail price record.")
        # The estimator accepts decimal strings. Keep the unrounded JSON price
        # in the raw fields used for comparison and publication.
        item = catalog_item({k: str(v) if isinstance(v, D) else v for k, v in rate.items()})
        if item.currency_code.upper() == "USD" and item.price_type.casefold() == "consumption":
            items.append(item)
    selected = []
    for item in effective_prices(items, pricing_instant(as_of)):
        if not item.schedule_ambiguous:
            row = item.raw.copy()
            row["type"] = "Consumption"
            row["currencyCode"] = "USD"
            row.setdefault("meterId", "")
            row.setdefault("skuName", "")
            selected.append(row)
    return selected


def _schedule_key(rate, as_of):
    # Multiple SKUs can share display names. Keep only the selected SKU's tiers.
    if as_of is None:
        return rate_key(rate)[:-2]
    return (*rate_key(rate)[:-2], *(rate.get(k, "") for k in ("productId", "skuId", "armSkuName")))


def check(run, batch, rate_source, *, as_of=None):
    files = list(run.glob("*/rows.json"))
    if len(files) != 1:
        raise ValueError("Supply a run folder containing exactly one estimator output.")
    results = json.loads(files[0].read_text(encoding="utf-8"), parse_float=D)["rows"]
    table = {r["resourceId"]: r for r in results}
    records = [x for v in batch.values() for x in v["records"]]
    if (
        len(results) != len(table)
        or len(records) != len(results)
        or {r["data"]["ResourceId"] for r in records} != set(table)
    ):
        raise ValueError("Inputs and estimate rows do not agree.")
    catalog = snapshot_rates(rate_source, as_of)
    lookup = {}
    ambiguous = set()
    for rate in catalog:
        key = rate_key(rate)
        if as_of is not None and key in lookup and lookup[key] != rate:
            ambiguous.add(key)
        lookup[key] = rate
    used = set()
    for rec in records:
        row = table[rec["data"]["ResourceId"]]
        info = rec["data"]
        region = info.get("Region") or info.get("TrafficZone") or info.get("BillingZone")
        if (
            row["status"] != "priced"
            or row["warnings"]
            or row["currency"] != "USD"
            or row["scenarioName"] != info["ScenarioName"]
            or row["serviceId"] != info["ServiceId"]
            or row["region"].lower() != region.lower()
            or not row["components"]
        ):
            raise ValueError(f"Review estimator output for {row['resourceId']}")
        total = D(0)
        for c in row["components"]:
            if not c["matched"] or not c["rateBands"]:
                raise ValueError(row["resourceId"])
            subtotal = D(0)
            for band in c["rateBands"]:
                key = (
                    c["pricingRegion"].lower(),
                    c["retailService"],
                    *identity(c),
                    band["meterId"],
                    band["tierMinimumUnits"],
                )
                if key not in lookup:
                    raise ValueError(f"No matching rate in snapshot {as_of}: {key}")
                if key in ambiguous:
                    raise ValueError(f"Ambiguous meter in snapshot {as_of}: {key}")
                rate = lookup[key]
                if rate.get("effectiveEndDate"):
                    rec.setdefault("rate_ends", {})[c["meterName"]] = rate["effectiveEndDate"]
                if (
                    D(str(rate["unitPrice"])) != band["unitPrice"]
                    or rate["currencyCode"] != "USD"
                    or rate["type"] != "Consumption"
                    or rate["serviceName"] != c["retailService"]
                    or any(
                        rate[k] != c[k]
                        for k in ("skuName", "productName", "meterName", "unitOfMeasure")
                    )
                ):
                    raise ValueError(key)
                used.add(_schedule_key(rate, as_of))
                subtotal += band["billedQuantity"] * band["unitPrice"]
            if abs(subtotal - c["monthlyCost"]) > D("0.0000001"):
                raise ValueError(row["resourceId"])
            total += subtotal
        if abs(row["totalMonthlyCost"] - total) > D("0.0000001"):
            raise ValueError(row["resourceId"])
        rec["result"] = row
    # Preserve complete schedules for the used identities, including free bands.
    keep = [
        {k: r.get(k, "") for k in PRICE_FIELDS} for r in catalog if _schedule_key(r, as_of) in used
    ]
    return sorted(keep, key=rate_key)


def summarize(case, item):
    records = item["records"]
    capacity = [x for x in records if x["basis"] == "capacity"]
    services = sorted({x["data"]["ServiceId"] for x in records})
    status = "Partial" if records else "Blocked"
    if not records:
        scope = "No priced rows"
    elif set(services) == {"Mgmt_LogAnalytics"}:
        scope = "Log ingestion only"
    elif set(services) <= {"Mgmt_LogAnalytics", "Security_KeyVault"}:
        scope = "Logs or secrets only"
    elif not capacity:
        scope = "Example usage only"
    elif len(capacity) == len(records):
        scope = "Capacity only"
    else:
        scope = "Capacity + examples"

    def sums(group):
        return periods(sum(x["result"]["totalMonthlyCost"] for x in group) if group else None)

    regions = sorted({r["data"]["Region"] for r in records if "Region" in r["data"]})
    return dict(
        case=case,
        group=item["group"],
        status=status,
        scope=scope,
        region=", ".join(regions)
        or ("Zone 1 only" if records else ", ".join(item["places"]) or "Unresolved"),
        fixture=any(v.startswith("tests/") for v in item["used"]),
        capacity=sums(capacity),
        amount=sums(records),
        services=services,
        count=len(records),
    )


def headline(s):
    region = s["region"] + (" (test example)" if s["fixture"] else "")
    first = f"**{s['status']} · {s['scope']} · {region}**"
    if s["status"] == "Blocked":
        return first + "\n\nNo defensible subtotal is available. Missing prices are unknown."
    lines = [
        first,
        "",
        "| USD retail | Average day | Average month | Year |",
        "|---|---:|---:|---:|",
    ]
    if s["capacity"][0] is not None:
        lines.append("| Priced capacity | " + figures(s["capacity"]) + " |")
    if s["scope"] != "Capacity only":
        label = "Including example usage" if s["capacity"][0] is not None else s["scope"]
        lines.append("| " + label + " | " + figures(s["amount"]) + " |")
    lines += ["", "The subtotal covers only the priced items. Unresolved costs are excluded."]
    return "\n".join(lines)


def details(case, item, s, date, scenario, caveat=""):
    import blocked
    import limited
    import sizing

    starter = ROOT / case
    path = starter / DETAIL
    folder = path.parent
    src = ROOT / item["folder"]

    def tf(name):
        return link(folder, src / name)

    lines = [
        f"# Cost estimate for `{case}`",
        "",
        headline(s),
        "",
        f"{date} · {s['group']} · [Terraform source]({tf('.')}/) · "
        f"[Comparison and assumptions]({link(folder, CAT / 'cost-estimates.md')})",
        "",
    ]
    if caveat:
        lines += [
            (
                f"**Deployment check.** {caveat} "
                f"[Review assumptions]({link(folder, ROOT / 'scripts/cost-estimates/scope-checks.csv')})"
            ),
            "",
        ]
    if item["places"]:
        lines += [
            "Deployment locations in the source include " + ", ".join(item["places"]) + ". "
            "The headline identifies only priced regions for partial estimates.",
            "",
        ]
    if s["fixture"]:
        refs = sorted({u.split("#")[0] for u in item["used"] if "#" in u})
        lines += [
            "**Test inputs used.** Confirm the region and sizing against deployment inputs. "
            + " ".join(f"[{f}]({tf(f)})" for f in refs),
            "",
        ]
    elif "../topology.json#networks" in item["used"]:
        lines += [
            f"The [topology]({tf('../topology.json')}) supplies network and appliance counts.",
            "",
        ]
    elif "../topology.example.json#regions" in item["used"]:
        lines += [
            (
                f"The [example topology]({tf('../topology.example.json')}) supplies two regional "
                "deployments. For a single region, keep the shared zone once and only that region's resources."
            ),
            "",
        ]
    if any("#" not in x for x in item["used"]):
        lines += [
            f"[Example variables]({tf('terraform.tfvars.example')}) supplied missing required values. Explicit Terraform defaults take precedence.",
            "",
        ]
    if item["records"]:
        lines += [
            "## Priced items",
            "",
            "Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.",
            "",
            "| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |",
            "|---|---|---|---:|---:|---:|",
        ]
        notes = []
        for rec in item["records"]:
            result = rec["result"]
            resource = rec["address"].replace("|", "\\|")
            ref = f"[`{resource}`]({tf(rec['file'])})"
            label = "Capacity" if rec["basis"] == "capacity" else "Example"
            for c in result["components"]:
                bands = " + ".join(
                    f"{b['billedQuantity']:,.6f}".rstrip("0").rstrip(".")
                    + " × $"
                    + format(b["unitPrice"], "f")
                    for b in c["rateBands"]
                )
                name = c["meterName"]
                if c["productName"].endswith(" - SQL License"):
                    name = f"SQL license {name}"
                meter = f"{label} · {name} ({c['unitOfMeasure']}) · {bands}"
                lines.append(
                    f"| {ref} | {c['pricingRegion']} | {meter} | "
                    + figures(periods(c["monthlyCost"]))
                    + " |"
                )
            notes.append(f"- `{resource}` — {rec['note']}")
        lines += [
            "",
            "## Quantity assumptions",
            "",
            *dict.fromkeys(notes),
            "",
            f"[Bulk import](inventory.csv) · [Retail rates]({link(folder, CAT / 'cost-rates.csv')}) · [Reproduction instructions]({link(folder, ROOT / 'scripts/cost-estimates/README.md')})",
            "",
        ]
    guides = ROOT / "scripts/cost-estimates"
    guidance = blocked.GUIDANCE.get(case) or limited.GUIDANCE.get(case)
    lines += ["## How to complete this estimate", ""]
    if guidance:
        lines += [guidance, ""]
    if scenario["UsageRowsScaled"]:
        fields = {}
        for rec in item["records"]:
            inputs = sizing.usage_fields(rec["data"])
            if inputs:
                fields.setdefault(rec["data"]["ServiceId"], set()).update(inputs)
        lines += [
            "In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.",
            "",
            *[
                f"- `{service}` — " + ", ".join(f"`{name}`" for name in sorted(names))
                for service, names in sorted(fields.items())
            ],
            "",
            "### Usage scenarios",
            "",
            "The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.",
            "",
            "| Usage size | Average day | Average month | Year |",
            "|---|---:|---:|---:|",
        ]
        for size, factor in sizing.FACTORS.items():
            amounts = [D(scenario[f"{size}_{period}"]) for period in ("Day", "Month", "Year")]
            lines.append(f"| {size} ({factor}×) | " + figures(amounts) + " |")
        lines.append("")
    elif item["records"]:
        lines += [
            "Check the provisioned counts and hours in the [inventory](inventory.csv). This case has no variable usage example to resize. Add applicable metered usage separately.",
            "",
        ]
    else:
        lines += [
            "Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.",
            "",
        ]
    lines += [
        f"Use the [sizing and traffic guide]({link(folder, guides / 'SIZING.md')}) for measurements and examples. "
        f"Use the [supplemental CSV]({link(folder, guides / 'SUPPLEMENTAL.md')}) for unpriced charges or private quotes. Check existing items first so each charge appears once.",
        "",
    ]
    lines += ["## What to confirm", ""]
    by_reason = defaultdict(list)
    for addr, file, why in item["gaps"]:
        by_reason[why].append(f"[`{addr}`]({tf(file)})")
    for why, refs in by_reason.items():
        lines.append("- " + why + " " + ", ".join(dict.fromkeys(refs)))
    for name, end in sorted(
        {pair for rec in item["records"] for pair in rec.get("rate_ends", {}).items()}
    ):
        lines.append(
            f"- The saved {name} rate ends at {end}. Refresh it for later usage. "
            "The yearly figure assumes the snapshot price for all 12 months."
        )
    lines.append(
        "- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once."
    )
    if item["records"] and set(item["places"]) - {x["data"].get("Region") for x in item["records"]}:
        lines.append(
            "- Review any additional regions in the source. Only the listed regional, global or zone meters were priced."
        )
    if not item["places"]:
        lines.append("- Confirm the actual deployment regions before adding regional charges.")
    if not item["records"] and item["gaps"]:
        lines.append("- Resolve these inputs before preparing a priced import.")
    lines += [
        "",
        f"See the [measurement guide]({link(folder, CAT / 'cost-estimates.md')}#estimating-usage) for sizing examples and shared allowances.",
    ]
    update_page(path, "\n".join(lines) + "\n")
    if item["records"]:
        write_csv(folder / "inventory.csv", [rec["data"] for rec in item["records"]])
    section = headline(s) + f"\n\n[{date} · Cost details and missing inputs]({DETAIL.as_posix()})"
    readme(starter / "README.md", section)


def pilot():
    # Preserve the original pilot. Read its published figures without a second estimate.
    text = (ROOT / PILOT / "README.md").read_text(encoding="utf-8")

    def numbers(prefix):
        row = next(line for line in text.splitlines() if line.startswith(prefix))
        amounts = tuple(D(x.replace(",", "")) for x in re.findall(r"\$([\d,]+\.\d+)", row))
        if len(amounts) != 3:
            raise ValueError("Unexpected pilot table")
        return amounts

    return dict(
        case=PILOT,
        group="Starter",
        status="Partial",
        scope="Capacity + examples",
        region="eastus2",
        fixture=False,
        capacity=numbers("| Provisioned capacity |"),
        amount=numbers("| Capacity plus example"),
        count=3,
        services=["Mgmt_LogAnalytics", "Web_AppServiceLinux", "Web_SignalR"],
    )


def comparison(summaries, date):
    rows = []
    for s in summaries:
        record = dict(
            Path=s["case"],
            Kind=s["group"],
            Region=s["region"],
            TestInputs="Yes" if s["fixture"] else "No",
            Status=s["status"],
            Scope=s["scope"],
            Currency="USD",
            Snapshot=PILOT_DATE if s["case"] == PILOT else date,
            PricedRows=s["count"],
        )
        for column, name in [("capacity", "Capacity"), ("amount", "PricedSubtotal")]:
            for label, amount in zip(("Day", "Month", "Year"), s[column], strict=True):
                record[name + label] = display(amount, False)
        record["Services"] = " / ".join(s["services"])
        record["Details"] = (Path(s["case"]) / DETAIL).as_posix()
        rows.append(record)
    write_csv(CAT / "cost-estimates.csv", rows, list(rows[0]))
    counts = Counter((s["group"], s["status"]) for s in summaries)
    areas = Counter(s["scope"] for s in summaries)
    lines = [
        "# Azure architecture cost comparison",
        "",
        (
            "[Azure Pricing Calculator checks](../scripts/cost-estimates/VALIDATION.md) · "
            "[Coverage by size](cost-validation.csv) · "
            "[Remaining comparisons](cost-calculator-backlog.csv) · "
            "[Input review](cost-input-review.csv) · "
            "[Estimating before deployment](../scripts/cost-estimates/EVIDENCE.md)"
        ),
        "",
        f"USD retail · {date} · [Download the comparison CSV](cost-estimates.csv) · [Retail rates](cost-rates.csv) · [Method and reproduction](../scripts/cost-estimates/README.md)",
        "",
        "[Excel comparison](cost-estimates.xlsx) · [Missing inputs by case](cost-blockers.md) · [S/M/L/XL estimates](cost-scenarios.csv) · [Sizing and traffic guide](../scripts/cost-estimates/SIZING.md) · [Private quotes](../scripts/cost-estimates/SUPPLEMENTAL.md)",
        "",
        "**Read each row as a separate deployment.** Open its linked breakdown before comparing costs. A partial subtotal excludes unpriced components. A blank or dash means no supported amount was established. "
        "Companions can depend on their parent. Shared billing allowances and overlapping infrastructure make a sum of this table misleading.",
        "",
        "| Deployment type | Partial | Blocked | Total |",
        "|---|---:|---:|---:|",
    ]
    for group in ("Starter", "Companion"):
        p, b = counts[group, "Partial"], counts[group, "Blocked"]
        lines.append(f"| {group} | {p} | {b} | {p + b} |")
    lines += [
        "",
        f"**{areas['Log ingestion only'] + areas['Logs or secrets only']} cases cover only log ingestion or secret operations.** "
        "A low subtotal for one of these cases says little about the cost of running the workload. "
        "The CSV separates priced capacity from the subtotal including examples. Both figures describe the same deployment.",
        "",
        "## Estimating usage",
        "",
        "- **Time and scale.** One year is 365 days or 8,760 hours. An average month is 730 hours. Verify how many instances stay provisioned and the hours at each scale level. Annual amounts use unrounded monthly charges times 12. Daily amounts divide the annual figure by 365.",
        "- **Logs.** A workspace example uses 10 GB monthly across linked telemetry sources, including any Application Insights ingestion once. Check [billable usage](https://learn.microsoft.com/en-us/azure/azure-monitor/logs/analyze-usage) and allocate the [5 GB monthly Azure Monitor allowance](https://azure.microsoft.com/en-us/pricing/details/monitor/) once per billing account. Add retained GB-months beyond included retention. Sentinel analysis has its own assumptions.",
        "- **Storage.** Example storage rows typically assume 10 GB and 10,000 writes per account monthly. Use average occupied GB, measured operations by type, retrieval, retention, snapshots and replication. Check whether an existing account already incurs part of the charge.",
        "- **Traffic.** For each route multiply daily deliveries by mean delivered bytes and by 365/12, then divide by one billion for decimal GB per average month. For a 100 kB response, 25,000, 100,000, 400,000 and 1 million deliveries per day imply about 76.0, 304.2, 1,216.7 and 3,041.7 GB respectively. Validate destinations, cache hits and [transfer pricing](https://azure.microsoft.com/en-us/pricing/details/bandwidth/). A request can traverse multiple separately metered hops. Only explicitly listed traffic is priced.",
        "- **Requests and AI.** Use executions times average resource duration or input and output tokens per request. Example model rows use uncached regional token rates. Verify [model versions and availability](../ai-ml/MODEL_INVENTORY.md). Token quotas do not measure consumption.",
        "- **Shared services.** Reconcile DNS zone tiers, Service Bus base charges, logging and other free allowances across actual subscriptions and accounts. Confirm applicable discounts and taxes separately.",
        "",
        (
            "An asterisk after the region identifies a Terraform test fixture. Confirm its values before using the estimate. Zone-only prices use the stated billing zone. "
            f"The [SignalR pilot](../web/signalr-realtime/examples/cost-estimate/README.md) retains its own rate file from {PILOT_DATE}."
        ),
        "",
    ]
    for group in ("Starter", "Companion"):
        lines += [
            f"## {group} estimates",
            "",
            "| Use case | Regions | Status | Priced scope | Day | Month | Year |",
            "|---|---|---|---|---:|---:|---:|",
        ]
        for s in summaries:
            if s["group"] != group:
                continue
            case = s["case"]
            region = s["region"] + ("\\*" if s["fixture"] else "")
            lines.append(
                f"| [{case}](../{case}/{DETAIL.as_posix()}) | {region} | {s['status']} | {s['scope']} | "
                + figures(s["amount"])
                + " |"
            )
        lines.append("")
    update_page(CAT / "cost-estimates.md", "\n".join(lines))


def publish(run, catalog, date):
    import blocked
    import limited
    import scenarios
    from gap_report import LIMITED, write_report

    mapping = json.loads((run / "mapping.json").read_text(encoding="utf-8"))
    roots, starters = cases()
    if set(roots) != set(mapping) | {PILOT} or PILOT in mapping:
        raise ValueError("The run does not cover the current native roots exactly once.")
    rates_used = check(run, mapping, catalog, as_of=date)
    missing = (
        {k for k, v in mapping.items() if not v["records"] or summarize(k, v)["scope"] in LIMITED}
        - blocked.GUIDANCE.keys()
        - limited.GUIDANCE.keys()
    )
    if missing:
        raise ValueError(f"Missing guidance for {missing}")
    variants = scenarios.compare(mapping, catalog, date)
    by_case = {r["Path"]: r for r in variants}
    with (
        Path(__file__)
        .with_name("scope-checks.csv")
        .open(encoding="utf-8-sig", newline="") as stream
    ):
        caveats = {
            row["Path"]: row["DeploymentCaveat"] for row in csv.DictReader(stream, strict=True)
        }
    summaries = [pilot()]
    for case, item in sorted(mapping.items()):
        result = summarize(case, item)
        details(case, item, result, date, by_case[case], caveats.get(case))
        summaries.append(result)
    write_csv(CAT / "cost-rates.csv", rates_used, PRICE_FIELDS)
    comparison(sorted(summaries, key=lambda s: s["case"]), date)
    write_csv(CAT / "cost-scenarios.csv", variants, list(variants[0]))
    write_report(CAT)
    print(
        f"{len(starters)} starters and {len(roots) - len(starters)} companions. "
        f"{sum(x['count'] for x in summaries)} priced rows including the retained pilot."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--run",
        required=True,
        type=Path,
        help="Local estimator output directory outside the source tree",
    )
    parser.add_argument(
        "--catalog", required=True, type=Path, help="Azure retail CSV or JSON snapshot"
    )
    parser.add_argument(
        "--date",
        required=True,
        type=calendar_date.fromisoformat,
        help="Rate snapshot date in YYYY-MM-DD format",
    )
    parser.add_argument(
        "--estimate",
        action="store_true",
        help="Extract inputs and run the estimator before publishing",
    )
    args = parser.parse_args()
    if args.estimate:
        price(build(), args.run, args.catalog, as_of=args.date.isoformat())
    publish(args.run, args.catalog, args.date.isoformat())
