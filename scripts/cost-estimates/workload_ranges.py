"""Reproduce isolated workload comparisons for the incomplete cost estimates."""

import argparse
import csv
import io
import json
from collections import Counter
from decimal import Decimal
from functools import lru_cache

import aks_workloads
import application_demand
import companion_demand
import gap_report
import governance_demand
import infrastructure_demand
import inventory
import messaging_workloads
import netapp_workloads
import operations_demand
import protection
import publish
import retention_review
import sandbox_costs
import stock_requests
import usage_meters
import workflow_demand
import workload_review as review
from optional_rates import flat_rate
from pilots import ai_tokens, ingestion, replication, retention

ROOT = review.HERE.parents[1]
REPORT = publish.CAT / "cost-workload-ranges.csv"
DOCS = "scripts/cost-estimates/"
SENTINEL = "security/azure-sentinel-siem/incident-response"
COMMON_LOGS = "Analytics Logs and any listed vault"
AGENT = "ai-ml/azure-ai-foundry-agent-baseline/"
FIELDS = (
    "Path",
    "Driver",
    "Scenario",
    "Quantity",
    "Unit",
    "MonthlyUSD",
    "Treatment",
    "Assumptions",
    "Source",
    "Exclusions",
)


def point(
    path,
    driver,
    scenario,
    quantity,
    unit,
    assumptions,
    source,
    exclusions,
    usd=None,
    treatment="Component",
):
    quantity = Decimal(quantity)
    amount = None if usd is None else Decimal(usd)
    if any(not n.is_finite() or n < 0 for n in (quantity, amount) if n is not None):
        raise ValueError(f"Invalid quantity or charge for {path}")
    price = ""
    if amount is not None:
        price = format(amount, "f") if 0 < amount < Decimal("0.01") else review.money(amount)
    return {
        "Path": path,
        "Driver": driver,
        "Scenario": scenario,
        "Quantity": format(quantity, "f"),
        "Unit": unit,
        "MonthlyUSD": price,
        "Treatment": "Quantity only" if amount is None else treatment,
        "Assumptions": assumptions,
        "Source": source,
        "Exclusions": exclusions,
    }


def logs_and_secrets(cases):
    demo = lru_cache(None)(ingestion.estimate)
    for path, case in cases.items():
        if case["Scope"] not in gap_report.LIMITED:
            continue
        line, vault = review.components(case)
        ops = int(vault["SecretOperations"]) if vault else None
        folder = path + "/terraform"
        resources, gaps, _, _ = inventory.extract(path, folder, inventory.parse(folder))
        days, _ = retention_review.check_settings(path, line, resources, gaps)
        for mode, prior in [("normal", "0"), ("burst", "0"), ("burst", "5")]:
            logs = demo(prior, demo=mode, region=case["Region"])
            result = review.replacement(case, vault, logs, days, 31, ops)
            assumptions = (
                f"{case['Region']} synthetic 30-day month. {prior} GB prior usage. "
                f"{days} days configured with 31 included."
            )
            if ops is not None:
                assumptions += f" {ops} secret operations."
            yield point(
                path,
                COMMON_LOGS,
                f"{mode}, {prior} GB prior",
                logs["billableGB"],
                "GB before grants",
                assumptions,
                DOCS + "pilots/INGESTION.md",
                "Other log plans, variable retention and application costs.",
                result["replacementMonthUSD"],
                "Replacement",
            )


def containers():
    for case in aks_workloads.scenarios():
        for field, unit in [("vcpuHours", "vCPU-hours"), ("gibHours", "GiB-hours")]:
            yield point(
                case["path"],
                "Pod requests in " + unit,
                case["variant"],
                case[field],
                unit,
                f"{case['replicas']} replicas for {case['hours']} hours at requested resources.",
                DOCS + "AKS_WORKLOADS.md",
                "Actual utilization, spare node capacity and cluster charges.",
            )
    for hours in (160, 730):
        node = aks_workloads.extra_node(hours)
        yield point(
            "compute/aks-baseline/examples/gitops",
            "One additional user node",
            f"{hours} hours",
            hours,
            "VM-hours",
            f"{node['region']} Linux {node['sku']} only if another node is needed.",
            DOCS + "AKS_WORKLOADS.md",
            "Existing nodes, disks, network and cluster fees.",
            node["monthlyUSD"],
        )
    for mode, pair in stock_requests.EXAMPLES.items():
        for grants in ("full", "exhausted"):
            result = stock_requests.estimate(pair, pair, grants=grants)
            yield point(
                AGENT + "stock-requests",
                "Container Apps compute",
                f"{mode}, grants {grants}",
                2 * sum(pair) // 3600,
                "replica-hours",
                "Two services at the same profile. Each replica requests 0.5 vCPU and 1 GiB.",
                DOCS + "STOCK_REQUESTS.md",
                "Requests, model usage, shared dependencies and networking.",
                result["monthlyUSD"],
            )
    for route, observation in ai_tokens.demo()["cases"].items():
        rates = observation["syntheticUSDPer1000Turns"]
        for turns in (1000, 10000):
            for assumption, usd in rates.items():
                if assumption == "noTokensOnFailure" and usd == rates["fullTokensOnFailure"]:
                    continue
                failures = (
                    "full tokens on failure"
                    if assumption == "fullTokensOnFailure"
                    else "no tokens on failure"
                )
                yield point(
                    AGENT + "agent-pool",
                    "Model tokens",
                    f"{route}, {turns} turns, {failures}",
                    turns,
                    "turns/month",
                    "Repeat a tested routing path with synthetic token counts.",
                    DOCS + "pilots/AI.md",
                    "Search, memory, hosting and actual token lengths.",
                    Decimal(usd) * turns / 1000,
                )


def storage():
    guide = DOCS + "NETAPP_WORKLOADS.md"
    for schedule, quota in [("10minutes", 100), ("hourly", 100), ("daily", 256)]:
        for primary, replica in [(quota, quota), (quota, 0), (0, 0)]:
            result = netapp_workloads.share_example(schedule, primary, replica)
            yield point(
                "storage/netapp-cross-region/enterprise-share",
                "Replication and extra capacity",
                f"{schedule}, {primary}/{replica} GiB spare",
                result["transfer"]["totalQuantity"],
                "GiB transferred",
                f"{quota} GiB quota per site. East US to West US 2. "
                "Each constrained Premium pool expands by 1 TiB for 730 hours.",
                guide,
                "Existing pools, snapshot growth and client traffic.",
                result["monthlyUSD"],
            )
    for size in ("S", "M", "L", "XL"):
        for prior in ("0", "5"):
            result = netapp_workloads.teamcenter_example(size, prior)
            yield point(
                "storage/azure-netapp-files/teamcenter/baseline",
                "Analytics Logs",
                f"{size}, {prior} GB prior",
                result["billableGB"],
                "GB before grants",
                "East US 2. Three NSGs share a workspace and one ingestion grant.",
                guide,
                "Other logs, extended retention, servers, pools and licenses.",
                result["monthlyUSD"],
            )


def messaging():
    def plans(path, result, volume, unit, inputs, assumptions):
        for name, plan in result["plans"].items():
            if plan["usd"] is not None:
                yield point(
                    path,
                    "Messaging service",
                    f"{name}, {inputs}",
                    volume,
                    unit,
                    assumptions,
                    DOCS + "MESSAGING.md",
                    "Hosting, transfer, diagnostics and add-ons.",
                    plan["usd"],
                )

    for peak, daily in [(20, 20000), (1000, 2000000)]:
        yield from plans(
            "web/azure-web-pubsub",
            messaging_workloads.pubsub([(peak, daily)] * 30),
            daily * 30,
            "outbound messages",
            f"{peak} peak connections",
            f"One unit for 30 full days, {daily} billable outbound messages each day.",
        )
    for devices, pushes in [(500, 1000000), (200000, 110000000)]:
        yield from plans(
            "integration/azure-notification-hubs",
            messaging_workloads.notifications(devices, pushes),
            pushes,
            "pushes/month",
            f"{devices} active devices",
            "One namespace using the subscription's entire allowance for its tier.",
        )
    for devices, messages in [(2, 10000), (100, 600000)]:
        yield from plans(
            "industry/iot-central",
            messaging_workloads.iot(devices, messages),
            messages,
            "messages in 730 hours",
            f"{devices} active devices",
            "Existing eligible app only. Steady usage through the accrual period.",
        )


def usage(model, meter, quantity, prior=0):
    return usage_meters.estimate(model, [(meter, str(quantity), str(prior))])[
        "incrementalMonthlyUSD"
    ]


def transactions():
    for pages in (10000, 100000, 1100000):
        for meter in ("read", "prebuilt", "custom"):
            yield point(
                "ai-ml/azure-form-recognizer",
                "Document Intelligence",
                f"{meter}, {pages} pages",
                pages,
                "pages/month",
                "S0 East US 2. One analysis per page with no prior volume.",
                DOCS + "USAGE.md",
                "Training, add-ons and commitment tiers.",
                usage("documents", meter, pages),
            )
    for calls in (50, 500, 5000):
        # Round fractions at the individual matrix request boundary.
        transactions = calls * ((5 * 10 + 3) // 4)
        for prior in (0, 1000):
            yield point(
                "industry/azure-maps",
                "Route matrices",
                f"{calls} calls, {prior} prior transactions",
                transactions,
                "transactions/month",
                "G2. Five origins by ten destinations per call. Four cells per transaction.",
                DOCS + "USAGE.md",
                "Tiles, geocoding and other API calls.",
                usage("maps", "routing", transactions, prior),
            )
    source = SENTINEL + "/workflow.json"
    definition = json.loads((ROOT / source).read_text(encoding="utf-8-sig"))
    actions = sorted(a["type"] for a in definition["actions"].values())
    if actions != ["Compose", "Http"]:
        raise ValueError("Recheck incident workflow actions.")
    for prior in (0, 4000):
        for cases in (100, 1000, 10000):
            count = 2 * cases * len(actions)
            yield point(
                SENTINEL,
                "Consumption built-in actions",
                f"{cases} cases, {prior} prior actions",
                count,
                "executions/month",
                "Assume pilot enabled and two successful runs per approved case. "
                "One HTTP and one Compose per run.",
                source,
                "Managed trigger, failed runs, Automation jobs, storage and Sentinel charges.",
                usage("logic", "actions", count, prior),
            )
        for count in (1000, 4000, 40000):
            yield point(
                "integration/azure-logic-apps-consumption",
                "Consumption built-in actions",
                f"{count} actions, {prior} prior actions",
                count,
                "executions/month",
                "East US 2 monthly built-in executions, including retries if any.",
                DOCS + "USAGE.md",
                "Managed connectors, storage, integration accounts and downstream calls.",
                usage("logic", "actions", count, prior),
            )


def sandbox():
    for profile, hours in [
        ("staged_management", None),
        ("private_jump", None),
        ("linux_workload", None),
        ("linux_workload", "160"),
    ]:
        result = sandbox_costs.estimate(profile, vm_hours=hours)
        yield point(
            sandbox_costs.CASE,
            "Sandbox profile including logs",
            profile + (" deallocated part-time" if hours else ""),
            result["vmBillableHours"] or 0,
            "VM-hours",
            "M profile. Fixed network resources remain allocated for 730 hours.",
            sandbox_costs.FIXTURE,
            result["excludes"],
            result["partialMonthlyUSD"],
            "Replacement",
        )


VAULTS = {
    "devops/backup-disaster-recovery": "GRS",
    "devops/backup-recovery-vault": "RA-GRS",
    "disaster-recovery/backup-policy-vms": "RA-GRS",
    "disaster-recovery/backup-vms": "GRS",
}
RECOVERY = {
    "devops/site-recovery": (4, "tests/multitier.tftest.hcl"),
    "disaster-recovery/site-recovery": (1, "site_recovery.tf"),
    "disaster-recovery/site-recovery-avs": (1, "site-recovery-avs.tf"),
    "devops/backup-disaster-recovery": (1, "backup-disaster-recovery.tf"),
}


def continuity():
    for path, redundancy in VAULTS.items():
        for size in (50, 51, 500, 501):
            result = protection.backup([str(size)], redundancy, "500")
            yield point(
                path,
                "VM Backup",
                f"{size} GB, {redundancy}",
                size,
                "GB before compression",
                "Assume one protected Azure VM in East US 2 and an independent 500 GB-months of vault storage.",
                f"{path}/AVM_Terraform/{path.split('/')[-1]}.tf",
                "Other protected items, snapshots, restore and operations.",
                result["incrementalMonthlyUSD"],
            )
    for path, (count, file) in RECOVERY.items():
        for start in ("2026-12-01", "2026-11-15", "2026-10-01"):
            result = protection.recovery("2026-12", [(start, "2026-12-31")] * count)
            yield point(
                path,
                "Site Recovery",
                f"Protected since {start}",
                result["billableInstanceDays"],
                "paid instance-days",
                f"December 2026. Assume continuous protection to Azure for {count} {'VM' if count == 1 else 'VMs'}, "
                "each with its own 31-day grant.",
                f"{path}/terraform/{file}",
                "Replica storage, transfer, Traffic Manager, failover and other infrastructure.",
                result["incrementalMonthlyUSD"],
            )
    for path in ("devops/site-recovery", "disaster-recovery/site-recovery"):
        for gb in ("125.5", "1255"):
            result = replication.estimate("eastus2-westus2", "illustrative", delta_gb=gb)
            yield point(
                path,
                "Azure VM replication egress",
                f"{gb} GB delta",
                gb,
                "GB/month",
                "Aggregate billable delta from East US 2 to West US 2.",
                DOCS + "pilots/REPLICATION.md",
                "Initial sync, resync, other routes, replica capacity and protection fees.",
                result["incrementalMonthlyUSD"],
            )


def monitored_services():
    # Replace the whole monitoring example. The same GB must never be charged twice.
    for path, label, exclusions in [
        (
            "security/azure-attestation",
            "Attestation diagnostics",
            "Confidential compute and other diagnostic sinks.",
        ),
        (
            "governance/waf-governance",
            "Governance workspace",
            "Action group deliveries and remediation.",
        ),
    ]:
        source, workspace = application_demand.resource(path, "log_analytics_workspace")
        region = workspace["location"]
        days = workspace["retention_in_days"]
        allowance, price = ingestion.price(region)
        for daily in ("0.1", "1"):
            gb = Decimal(daily) * 30
            retained = retention.estimate(region, str(gb), days, 31)
            usd = max(gb - allowance, 0) * price + Decimal(retained["unroundedMonthlyUSD"])
            yield point(
                path,
                label,
                daily + " GB/day",
                gb,
                "GB before grants",
                f"Assume billable diagnostics for 30 days in {region}. Full allowance, {days} days of retention.",
                source,
                exclusions,
                usd,
                "Replacement",
            )

    # Move the HSM and its log workspace together to the eligible example region.
    path = "security/azure-payment-hsm"
    device, _ = flat_rate(
        "Microsoft Azure Payment HSM", "eastus", "payShield10K_LMK1_CPS60 Instance", "1 Hour"
    )
    allowance, price = ingestion.price("eastus")
    for count in (1, 2):
        yield point(
            path,
            "Payment HSM and workspace",
            f"East US, {count} device" + ("s" if count > 1 else ""),
            count * 730,
            "device-hours",
            "Move both resources from East US 2. Keep 10 GB combined logs and a full allowance.",
            DOCS + "EVIDENCE.md",
            "Eligibility, provider terms, networking and redundancy design.",
            count * 730 * device + max(10 - allowance, 0) * price,
            "Replacement",
        )


def validate(rows, cases):
    counts = Counter(row["Path"] for row in rows if row["Driver"] != COMMON_LOGS)
    if set(counts) != set(cases) or any(n < 2 for n in counts.values()):
        raise ValueError("Expected comparisons for every incomplete case and only those cases.")
    if len({(r["Path"], r["Driver"], r["Scenario"]) for r in rows}) != len(rows):
        raise ValueError("Duplicate workload point.")
    for row in rows:
        if not all(row[key] for key in FIELDS if key != "MonthlyUSD"):
            raise ValueError(f"Incomplete workload row for {row['Path']}")
        if not (ROOT / row["Source"]).is_file():
            raise ValueError(f"Missing source {row['Source']}")
        if row["Treatment"] not in {"Replacement", "Component", "Quantity only"} or (
            (row["MonthlyUSD"] == "") != (row["Treatment"] == "Quantity only")
        ):
            raise ValueError("Separate unpriced quantities from priced amounts.")


def comparisons():
    cases = review.active()
    rows = [
        *logs_and_secrets(cases),
        *containers(),
        *storage(),
        *messaging(),
        *transactions(),
        *sandbox(),
        *continuity(),
        *monitored_services(),
    ]
    for model in (
        application_demand,
        companion_demand,
        workflow_demand,
        governance_demand,
        infrastructure_demand,
        operations_demand,
    ):
        rows.extend(point(**case) for case in model.scenarios())
    validate(rows, cases)
    return sorted(rows, key=lambda r: (r["Path"], r["Driver"], r["Scenario"]))


def render(rows):
    stream = io.StringIO()
    writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true", help="Refresh the tracked CSV")
    mode.add_argument("--case", help="Print the comparisons for one deployment path")
    args = parser.parse_args()
    rows = comparisons()
    if args.case is not None:
        selected = [r for r in rows if r["Path"] == args.case]
        if not selected:
            parser.error("Choose an incomplete deployment from cost-workload-review.csv")
        print(render(selected), end="")
        return
    if args.write:
        REPORT.write_text(render(rows), encoding="utf-8", newline="\n")
    elif REPORT.read_text(encoding="utf-8-sig") != render(rows):
        parser.error("Stale workload ranges. Review inputs and run with --write.")
    print(f"{len(rows)} workload points across {len({r['Path'] for r in rows})} deployments.")


if __name__ == "__main__":
    main()
