"""Unpriced operating quantities for governance and security examples."""

import json
from pathlib import Path

import hcl2

ROOT = Path(__file__).resolve().parents[2]


def _resources(source, kind):
    blocks = hcl2.loads((ROOT / source).read_text(encoding="utf-8-sig"))["resource"]
    return [attrs for block in blocks for attrs in block.get("azurerm_" + kind, {}).values()]


def scenarios():
    rows = []

    def add(source, driver, unit, levels, assumptions, exclusions):
        path = "/".join(source.split("/")[:2])
        for scenario, quantity in levels:
            rows.append(
                {
                    "path": path,
                    "driver": driver,
                    "unit": unit,
                    "scenario": scenario,
                    "quantity": quantity,
                    "assumptions": assumptions,
                    "source": source,
                    "exclusions": exclusions,
                }
            )

    source = "governance/azure-advisor/terraform/advisor.tf"
    (group,) = _resources(source, "monitor_action_group")
    add(
        source,
        "Advisor email attempts",
        "emails/month",
        [(f"{n} matched events", n * len(group["email_receiver"])) for n in (10, 100)],
        "Illustrative Recommendation events with one action per match. No severity filter.",
        "Actual activity, suppression, retries and delivery failures.",
    )

    add(
        "governance/azure-blueprints/terraform/blueprints.tf",
        "Metadata deployment runs",
        "runs",
        [(f"{n} target groups", n) for n in (2, 20)],
        "One illustrative run per target. The embedded template has zero workload resources.",
        "Any additional published artifacts, downstream resources, SKUs and regions.",
    )

    source = "governance/azure-lighthouse/terraform/lighthouse.tf"
    (definition,) = _resources(source, "lighthouse_definition")
    roles = len({a["role_definition_id"] for a in definition["authorization"]})
    add(
        source,
        "Delegated role entries",
        "role and subscription pairs",
        [(f"{n} distinct subscriptions", n * roles) for n in (2, 20)],
        "Separate assignments assumed. One principal receives Reader and Contributor per subscription.",
        "Existing delegations, managed assets, tools and shared support.",
    )

    add(
        "governance/azure-policy-initiatives/terraform/tag-inheritance.tf",
        "Missing tags in the optional assignment",
        "resources",
        [
            ("Default off", 0),
            ("CostCenter audit, 100 resources", 5),
            ("Owner enforcement, 1000 resources", 50),
        ],
        "One group when enabled. Assume 5% of eligible resources lack its selected tag.",
        "Actual compliance, successful fixes and separately scheduled remediation.",
    )

    add(
        "governance/azure-tags-governance/terraform/azure-tags-governance.tf",
        "Environment tag gaps under assignment",
        "resources",
        [
            ("Definition alone", 0),
            ("External assignment, 100 resources", 10),
            ("External assignment, 1000 resources", 100),
        ],
        "No assignment here. If assigned separately, assume a tagged parent and 10% missing Environment.",
        "Actual assignments, remediation tasks and writes.",
    )

    source = "governance/cost-management/terraform/budget.tf"
    (budget,) = _resources(source, "consumption_budget_resource_group")
    alerts = budget["notification"]
    levels = []
    for forecast, actual in ((850, 750), (1100, 1050)):
        amounts = {"Forecasted": forecast, "Actual": actual}
        emails = sum(
            len(a["contact_emails"])
            for a in alerts
            if a["enabled"] and amounts[a["threshold_type"]] * 100 > 1000 * a["threshold"]
        )
        levels.append((f"Forecast {forecast}, actual {actual}", emails))
    add(
        source,
        "Budget email attempts",
        "emails/month",
        levels,
        "Illustrative values in billing currency for a 1000 budget. One attempt per exceeded rule.",
        "Actual notification history, billing data and recipient delivery.",
    )

    groups = "governance/management-groups/terraform/management_groups.tf"
    count = len(_resources(groups, "management_group"))
    add(
        groups,
        "Child subscriptions to review",
        "subscriptions",
        [(f"{n} per group", count * n) for n in (1, 10)],
        f"Assume distinct subscriptions under {count} groups. Group diagnostics share one workspace.",
        "Verify forwarding per subscription, duplicates and measured activity.",
    )

    add(
        "governance/policy-exemptions/terraform/policy.tf",
        "Disk inventory at waiver expiry",
        "disks",
        [(f"{n} affected VMs", 2 * n) for n in (10, 100)],
        "Assume two disks to reassess per affected VM in the exempt resource group.",
        "Actual compliance, disk tiers, sizes and remediation.",
    )

    add(
        "governance/resource-graph/terraform/resource_graph.tf",
        "VM query exports",
        "MB/30 days",
        [
            (period, runs * 100 * 1000 // 1_000_000)
            for period, runs in (("Daily", 30), ("Hourly", 720))
        ],
        "Assume 100 projected VM rows of 1000 bytes per run. The template only saves a query.",
        "Actual cadence, tag sizes, pagination, retries and export storage.",
    )

    add(
        "governance/sovereign-landing-zone/terraform/sovereign-landing-zone.tf",
        "Placements outside the location list",
        "placements",
        [
            ("Three listed locations only", 0),
            ("Add one eastus2 placement", 1),
            ("Add ten eastus2 placements", 10),
        ],
        "Start with one proposal per listed US Government location. The eastus2 default is outside the list.",
        "Real subscription, approved cloud, regional availability and table retention.",
    )

    source = "security/azure-key-vault-advanced/certificate-lifecycle/deployment.json"
    (schedule,) = [
        r["properties"]
        for r in json.loads((ROOT / source).read_text(encoding="utf-8"))["resources"]
        if r["type"].endswith("/schedules")
    ]
    if schedule["frequency"] != "Hour" or schedule["interval"] != 1:
        raise ValueError("Review certificate check cadence.")
    add(
        source,
        "Scheduled certificate checks",
        "checks",
        [("Default off", 0), ("Active 1 day", 24), ("Active 30 days", 720)],
        "One optional hourly reconciliation schedule. Assume every scheduled check runs.",
        "Renewals, webhook runs, worker time, key versions and cryptographic operations.",
    )

    source = "security/defender-for-cloud/terraform/defender-for-cloud.tf"
    plans = _resources(source, "security_center_subscription_pricing")
    types = {plan["resource_type"] for plan in plans if plan["tier"] == "Standard"}
    add(
        source,
        "Defender coverage reviews",
        "plan and subscription pairs",
        [("One subscription", len(types)), ("Ten subscriptions", 10 * len(types))],
        "Assume the configuration repeats independently. Review each Standard plan once per scope.",
        "Billable units by plan, existing coverage, subplans and scans.",
    )

    add(
        "security/entra-external-id/terraform/entra-external-id.tf",
        "Distinct active identities",
        "users/30 days",
        [("Same daily cohort", 1000), ("Disjoint daily cohorts", 30 * 1000)],
        "Assume 1000 active users daily in one PremiumP1 B2C directory. Deduplicate across days.",
        "Directory eligibility, contract terms and separately billed authentication events.",
    )

    add(
        "security/key-vault-managed-hsm/terraform/key-vault-managed-hsm.tf",
        "Managed HSM provisioned time",
        "pool-hours",
        [("Default off", 0), ("One modeled hour", 1), ("Full modeled month", 730)],
        "If enabled, one Standard_B1 pool. The modeled window can be shorter than its billable life.",
        "Soft-delete period, actual lifetime, regional terms and separate Standard vault.",
    )

    add(
        "security/managed-identity-federation/terraform/identity.tf",
        "Federated workload blob reads",
        "calls/30 days",
        [(f"{n} active pods", n * 30 * 24 * 60) for n in (2, 20)],
        "Assume one successful read per pod per minute through the same bound AKS service account.",
        "Existing cluster headroom, actual issuer, retries, storage tiers and transfer.",
    )

    add(
        "security/microsoft-defender-for-cloud/terraform/microsoft-defender-for-cloud.tf",
        "Assets needing a coverage check",
        "assets",
        [(f"{n} inventoried assets", n - covered) for n, covered in ((10, 8), (100, 80))],
        "One linked subscription. Assume 80% have verified coverage. No pricing plans are declared.",
        "Effective subscription plans, actual coverage, exports and retention.",
    )

    add(
        "security/pim-conditional-access/terraform/pim-conditional-access.tf",
        "Privileged access entitlement gaps",
        "users",
        [(f"{n} eligible admins", n - covered) for n, covered in ((10, 8), (100, 80))],
        "Assume separate eligibility approval and 80% covered. Reader membership alone is excluded.",
        "Actual group members, licensing terms and effective PIM or access policies.",
    )

    add(
        "security/policy-governance-landing-zone/terraform/policy-governance-landing-zone.tf",
        "Distinct resources needing review",
        "resources",
        [(f"{100 * n} indexed resources", (10 + 5 - 2) * n) for n in (1, 10)],
        "Per 100, assume 10 missing mandatory tags, 5 outside approved locations and 2 in both sets.",
        "Actual denials, fixes and downstream jobs. The assignment defines no remediation task.",
    )
    return rows
