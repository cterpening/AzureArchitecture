"""Build one independent inventory per Terraform root, with one bulk estimator call."""

import csv
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import data_services
import disks
import embedded
import infrastructure
import narrow_charges
import network
import platform_services
import profiles
import wan_charges
import workloads
from inventory import cases, extract, parse
from resource_guidance import RESOURCE_GUIDANCE

import compute

PILOT = "web/signalr-realtime"
PILOT_DATE = "2026-12-13"
EXCLUSIONS = {
    "monitor_metric_alert": "Check monitored time series, evaluation frequency and notifications.",
    "monitor_scheduled_query_rules_alert_v2": "Price log query frequency, time series and notifications.",
    "monitor_action_group": "Count chargeable notifications by channel and destination.",
    "resource_group_template_deployment": "Expand embedded ARM resources, service tiers and any dependent deployments.",
    "security_center_subscription_pricing": "Count protected resources and their Defender plans at subscription scope.",
    "recovery_services_vault": "Measure protected instances, replicated disks, change rate, backup storage and retention.",
    "data_protection_backup_vault": "Check protected resource count, backup volume and retention by tier.",
    "batch_pool": "Supply Batch dedicated and Spot node-hours by operating system and size.",
    "logic_app_workflow": "Count workflow triggers, actions, connector calls and stored history.",
    "logic_app_standard": "Check connector operations, storage and any workflow overages.",
    "digital_twins_instance": "Measure operations, messages and query units.",
    "managed_disk": "Provide disk tier, redundancy, provisioned GiB, IOPS and throughput.",
    "virtual_desktop_host_pool": "Add session host VM hours, user licensing and profile storage.",
    "communication_service": "Measure voice minutes, chat, SMS destinations and email volume.",
    "linux_function_app": "Measure executions, memory duration, scaling and storage for each function.",
    "monitor_autoscale_setting": "Use actual hours at each scale level instead of a steady worker count.",
    "service_fabric_cluster": "Include the underlying node pool, storage, networking and reliability tier.",
    "kubernetes_fleet_manager": "Confirm hub size and member cluster charges.",
    "azapi_resource": "Verify the ARM resource type, service SKU and usage outside the native profiles.",
}

# These declarations are relationships, metadata or children covered by their parent.
ANCILLARY = (
    "random_",
    "role_",
    "resource_group",
    "user_assigned_identity",
    "key_vault_",
    "monitor_diagnostic_setting",
    "monitor_activity_log_alert",
    "servicebus_",
    "management_group",
    "federated_identity",
    "api_management_",
    "site_recovery_",
    "policy_",
    "subscription_policy_",
    "backup_policy_",
    "virtual_machine_data_disk_attachment",
    "log_analytics_",
    "app_configuration_",
    "availability_set",
    "consumption_budget_",
    "linux_web_app_slot",
    "eventgrid_event_subscription",
    "virtual_desktop_",
    "web_pubsub_hub",
    "sentinel_",
    "security_center_workspace",
    "security_center_contact",
    "azuread_",
    "portal_dashboard",
    "notification_hub",
    "data_protection_backup_policy_",
    "dev_test_policy",
)


def mapping(r, resources):
    extra = disks.map_resource(r, resources)
    if extra and r["type"].endswith("_virtual_machine"):
        vm = compute.map_resource(r, resources)
        return (vm[0] + extra[0], vm[1] + extra[1])
    if extra:
        return extra
    infra = infrastructure.map_resource(r, resources)
    if infra and r["type"] == "azurerm_private_endpoint":
        return infra[0] + network.map_resource(r, resources)[0], infra[1]
    if infra:
        return infra
    for module in [
        narrow_charges,
        workloads,
        profiles,
        platform_services,
        compute,
        data_services,
        network,
    ]:
        match = module.map_resource(r, resources)
        if match is not None:
            return match
    t = r["type"].removeprefix("azurerm_")
    if t in EXCLUSIONS:
        return [], [EXCLUSIONS[t]]
    if t == "linux_web_app" and any(x["type"] == "azurerm_service_plan" for x in resources):
        return [], []
    if t.startswith(ANCILLARY):
        return [], []
    return [], [
        RESOURCE_GUIDANCE.get(
            r["type"],
            "Match the resource type, region and SKU from the release plan to a billing meter. Record the usage quantity, unit and rate source before adding it.",
        )
    ]


def build(parsed=None, *, only=None):
    roots, starters = cases()
    batch = {}
    for case, folder in roots.items():
        if case == PILOT or (only is not None and case not in only):
            continue
        resources, unresolved, places, used = (
            parsed[case] if parsed else extract(case, folder, parse(folder))
        )
        resources, unresolved, places, used = wan_charges.expand(
            case, folder, resources, unresolved, places, used
        )
        extra, issues = embedded.expand(case, folder, resources, used)
        if extra:
            resources = [r for r in resources if r["address"] != embedded.PARENT] + extra
        gaps = [*unresolved, *issues]
        records = []
        for r in resources:
            items, issues = mapping(r, resources)
            if r["type"] == "azurerm_service_plan" and r["attrs"].get("sku_name") in ("Y1", "FC1"):
                issues = [
                    "Supply function execution count, duration, memory and applicable grants."
                ]
            if any(x[0] == "IoT_EventGrid" for x in items):
                r = dict(
                    r,
                    address="+".join(
                        v["address"]
                        for v in resources
                        if v["type"] in ("azurerm_eventgrid_topic", "azurerm_eventgrid_domain")
                        and v["region"] == r["region"]
                    ),
                )
            if any(x[0] == "Mgmt_LogAnalytics" for x in items):
                r = dict(
                    r, address="+".join(v["address"] for v in resources if v["type"] == r["type"])
                )
            for i, (service, fields, basis, note) in enumerate(items, 1):
                if (
                    not r["region"]
                    and not fields.get("Region")
                    and not (fields.get("BillingZone") or fields.get("TrafficZone"))
                ):
                    issues.append(
                        "Supply the deployment region or resolve the referenced parent location."
                    )
                    continue
                identifier = case + "/" + r["address"] + ("#" + str(i) if len(items) > 1 else "")
                data = dict(
                    ServiceId=service, ResourceId=identifier, ScenarioName=case, Currency="USD"
                )
                if not (fields.get("BillingZone") or fields.get("TrafficZone")):
                    data["Region"] = r["region"]
                data.update(fields)
                data["Notes"] = basis.title() + ". " + note.removeprefix("Example. ")
                records.append(
                    dict(
                        data=data,
                        address=r["address"],
                        file=r["file"],
                        basis=basis,
                        note=note,
                        count=r["count"],
                    )
                )
            gaps.extend((r["address"], r["file"], message) for message in dict.fromkeys(issues))
        if case == "web/wordpress-aks":
            gaps.append(
                (
                    "AKS and storage",
                    "variables.tf",
                    "Check incremental AKS node-hours and NetApp pool capacity for the 100 GiB claim declared in kubernetes/workload.yaml.",
                )
            )
        batch[case] = dict(
            folder=folder,
            group="Starter" if case in starters else "Companion",
            places=places,
            used=used,
            gaps=gaps,
            records=records,
        )
    return batch


def write_csv(path, rows, fields=None):
    if not fields:
        fields = list(dict.fromkeys(key for row in rows for key in row if key != "Notes")) + [
            "Notes"
        ]
    with Path(path).open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def prepare(batch, source, definitions):
    # Building inventories from Terraform does not require the separate estimator.
    from azure_cost_est.estimator.orchestrator import read_estimate_requests
    from azure_cost_est.validation.preflight import validate_requests

    rows = [rec["data"] for case in batch.values() for rec in case["records"]]
    assert len({r["ResourceId"] for r in rows}) == len(rows)
    write_csv(source, rows)
    requests = read_estimate_requests(str(source), definitions_dir=definitions)
    report = validate_requests(requests, definitions_dir=definitions)
    if report.findings:
        raise ValueError(report.findings[:10])
    return len(requests)


def price(batch, directory, catalog, *, as_of=None):
    from azure_cost_est.estimator.orchestrator import run_estimate
    from azure_cost_est.pricing.client import pricing_instant

    instant = pricing_instant(as_of)
    directory = Path(directory)
    directory.mkdir(exist_ok=True, parents=True)
    source = directory / "inventory.csv"
    with TemporaryDirectory() as temp:
        definitions = profiles.definitions(temp)
        prepare(batch, source, definitions)
        result = run_estimate(
            str(source),
            str(directory / "architecture.xlsx"),
            definitions_dir=definitions,
            retail_catalog_path=str(catalog),
            pricing_as_of=instant,
        )
    (directory / "mapping.json").write_text(json.dumps(batch, indent=2), encoding="utf-8")
    return Path(result.rows_json_path)
