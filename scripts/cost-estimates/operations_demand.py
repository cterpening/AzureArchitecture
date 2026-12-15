"""Compare configured operations and illustrative demand without assigning charges."""

import json
from pathlib import Path

import hcl2

ROOT = Path(__file__).resolve().parents[2]
LOGS = "devops/azure-monitor-logs/terraform/"
BACKUP = "disaster-recovery/backup-vault/terraform/backup-vault.tf"


def _resources(source):
    doc = hcl2.loads((ROOT / source).read_text(encoding="utf-8-sig"))
    return {
        f"{kind.removeprefix('azurerm_')}.{name}": settings
        for block in doc["resource"]
        for kind, resources in block.items()
        for name, settings in resources.items()
    }


def _encoded(value):
    # Read reviewed jsonencode objects from python-hcl2. Keep references as strings.
    if not value.startswith("${jsonencode(") or not value.endswith(")}"):
        raise ValueError("Review the embedded Terraform object.")
    return json.loads(value[len("${jsonencode(") : -2])


def _check(source, valid):
    if not valid:
        raise ValueError(f"Review demand assumptions against {source}.")


def _points(source, driver, unit, assumptions, exclusions, *cases):
    for scenario, quantity in cases:
        yield dict(
            path=source.split("/terraform/")[0],
            driver=driver,
            scenario=scenario,
            quantity=quantity,
            unit=unit,
            assumptions=assumptions,
            exclusions=exclusions,
            source=source,
        )


def _monitoring():
    source = "devops/azure-dashboard/terraform/azure-dashboard.tf"
    dashboard = _encoded(_resources(source)["portal_dashboard.main"]["dashboard_properties"])
    time_range = dashboard["metadata"]["model"]["timeRange"]["value"]["relative"]
    _check(
        source,
        dashboard["lenses"] == {"0": {"order": 0, "parts": {}}}
        and time_range == {"duration": 24, "timeUnit": 1},
    )
    yield from _points(
        source,
        "Dashboard tile queries",
        "queries/month",
        "100 example views with the 24-hour lookback. One query per added tile per view.",
        "Automatic refresh, caching, query scan volume and ingestion.",
        ("Configured empty lens", 0),
        ("Example with one query tile", 100),
    )

    source = "devops/monitor-workbooks/terraform/workbooks.tf"
    workbook = _resources(source)["application_insights_workbook.main"]
    title, params = _encoded(workbook["data_json"])["items"]
    (window,) = params["content"]["parameters"]
    _check(
        source,
        (title["type"], params["type"]) == (1, 9)
        and window["name"] == "TimeRange"
        and window["value"] == {"durationMs": 3_600_000}
        and "query" not in window,
    )
    yield from _points(
        source,
        "Workbook queries",
        "queries/month",
        "100 example opens. The one-hour selector runs no query. Added queries run per open.",
        "Refresh, actual bytes scanned, table plans and any scan charges.",
        ("Configured workbook", 0),
        ("Example with two queries", 2 * 100),
    )

    source = LOGS + "monitoring.tf"
    workspace = _resources(source)["log_analytics_workspace.main"]
    days = workspace["retention_in_days"]
    solutions = [
        r
        for name, r in _resources(LOGS + "azure-monitor-logs.tf").items()
        if name.startswith("log_analytics_solution.")
    ]
    _check(
        source,
        days == 90
        and workspace["sku"] == "PerGB2018"
        and sorted(r["solution_name"] for r in solutions) == ["ContainerInsights", "VMInsights"]
        and all(
            r["workspace_resource_id"] == "${azurerm_log_analytics_workspace.main[0].id}"
            for r in solutions
        ),
    )
    yield from _points(
        source,
        "Gross retained Analytics data",
        "GB",
        f"Example 1 GB/day per active source for {days} days at workspace retention.",
        "Actual agents, other sources, table overrides, included days and ingestion charges.",
        ("VM data only", days),
        ("VM and container data", days * len(solutions)),
    )


def _alerts():
    source = "devops/service-health-alerts/terraform/servicehealth.tf"
    resources = _resources(source)
    receivers = resources["monitor_action_group.main"]["email_receiver"]
    events = []
    for name, alert in resources.items():
        if not name.startswith("monitor_activity_log_alert."):
            continue
        (criterion,) = alert["criteria"]
        (health,) = criterion["service_health"]
        (action,) = alert["action"]
        _check(
            source,
            criterion["category"] == "ServiceHealth"
            and action["action_group_id"] == "${azurerm_monitor_action_group.main.id}",
        )
        events.extend(health["events"])
    _check(
        source,
        len(receivers) == 1
        and sorted(events) == ["ActionRequired", "Incident", "Informational", "Maintenance"],
    )
    yield from _points(
        source,
        "Service Health email attempts",
        "emails/month",
        "Each example event matches one rule with one receiver. Count once across regions.",
        "Filtering before a match, suppression, retries and successful delivery.",
        ("One incident", len(receivers)),
        ("One event per type", len(events) * len(receivers)),
    )


def _template(source, name, kind):
    deployment = _resources(source)["resource_group_template_deployment." + name]
    (resource,) = _encoded(deployment["template_content"])["resources"]
    _check(source, resource["type"] == kind)
    return resource["properties"]


def _experiments():
    source = "devops/chaos-studio/terraform/chaos_studio.tf"
    experiment = _template(source, "chaos_experiment", "Microsoft.Chaos/experiments")
    (step,) = experiment["steps"]
    (branch,) = step["branches"]
    (action,) = branch["actions"]
    _check(
        source,
        not experiment["selectors"] and action["type"] == "delay" and action["duration"] == "PT1M",
    )
    yield from _points(
        source,
        "Fault exposure",
        "target-minutes/month",
        "30 example runs. The delay has no target. The added fault lasts one minute per run.",
        "Wait time, fault pricing, retries and underlying infrastructure.",
        ("Configured delay only", 0),
        ("Example fault on two targets", 30 * 2),
    )

    source = "devops/image-builder/terraform/imagebuilder.tf"
    image = _template(source, "image_template", "Microsoft.VirtualMachineImages/imageTemplates")
    (output,) = image["distribute"]
    regions = output["replicationRegions"]
    _check(
        source,
        output["type"] == "SharedImage"
        and regions == ["${local.location}"]
        and output["galleryImageId"] == "${local.distribution_image_id}",
    )
    for label, successes, failures in [
        ("One success", 1, 0),
        ("Two successes and a failed attempt", 2, 1),
    ]:
        for driver, unit, quantity in [
            ("Temporary build compute", "VM-minutes", 30 * (successes + failures)),
            ("Retained gallery versions", "regional versions", successes * len(regions)),
        ]:
            yield from _points(
                source,
                driver,
                unit,
                "Example 30 VM-minutes per attempt. Keep each success in the template region.",
                "Builder size, staging storage, replica count, version bytes and lifetimes.",
                (label, quantity),
            )


def _projects():
    for filename, name in [
        ("azure-dev-box/terraform/devbox", "main"),
        ("deployment-environments/terraform/deployment_environments", "this"),
    ]:
        source = "devops/" + filename + ".tf"
        project = "dev_center_project." + name
        center = "dev_center." + name
        resources = _resources(source)
        _check(
            source,
            set(resources) == {center, project}
            and resources[project]["dev_center_id"] == "${azurerm_" + center + ".id}",
        )
        if name == "main":
            yield from _points(
                source,
                "Powered Dev Box time",
                "box-hours/month",
                "Examples use one box of fixed size on an eligible project before retirement.",
                "Eligibility, SKU, retained storage while off, licensing and migration.",
                ("Configured project without boxes", 0),
                ("Example 20 eight-hour days", 20 * 8),
                ("Example continuous month", 730),
            )
        else:
            yield from _points(
                source,
                "Deployment environment container runtime",
                "group-hours",
                "Example Linux ACI template with one group per environment for eight hours.",
                "Catalog setup, restarts and networking. The Dev Box limit covers boxes only.",
                ("Configured project without environments", 0),
                ("Example one environment", 8),
                ("Example two simultaneous environments", 2 * 8),
            )


def _labs():
    source = "devops/devtest-labs/terraform/devtest-labs.tf"
    lab = _resources(source)
    policy = lab["dev_test_policy.vm_count"]
    limit = int(policy["threshold"])
    _check(
        source,
        policy["fact_data"] == "UserOwnedLabVmCount"
        and limit == 5
        and policy["evaluator_type"] == "MaxValuePolicy"
        and lab["dev_test_policy.vm_size"]["threshold"]
        == "${jsonencode([Standard_B2s, Standard_B4ms, Standard_D2s_v3])}",
    )
    yield from _points(
        source,
        "DevTest allocation",
        "VM-hours/month",
        "Example Standard_B2s VMs for one user. Each allocated eight hours on 20 days.",
        "Retained disks, images, deallocation delays and other users.",
        ("One VM", 20 * 8),
        ("Per-user limit", limit * 20 * 8),
    )

    source = "devops/lab-services/terraform/lab_services.tf"
    (machine,) = _resources(source)["lab_service_lab.this"]["virtual_machine"]
    (sku,) = machine["sku"]
    _check(source, sku == {"name": "Classic_Fsv2_2_4GB_128_S_SSD", "capacity": 5})
    yield from _points(
        source,
        "Lab Services seat allocation",
        "seat-hours",
        f"Existing eligible labs before retirement. Example 10 hours per {sku['name']} seat.",
        "Template VM, actual schedules, idle shutdown delays and unused capacity.",
        ("One occupied seat", 10),
        ("All configured seats occupied", 10 * sku["capacity"]),
    )


def _versions():
    resources = _resources(BACKUP)
    policy = resources["data_protection_backup_policy_blob_storage.main"]
    _check(
        BACKUP,
        policy["operational_default_retention_duration"] == "P30D"
        and set(policy) == {"name", "vault_id", "operational_default_retention_duration"}
        and not any(key.startswith("data_protection_backup_instance") for key in resources),
    )
    days = int(policy["operational_default_retention_duration"][1:-1])
    yield from _points(
        BACKUP,
        "Prior blob version payload",
        "GiB",
        f"Examples attach one source account and retain distinct prior data for {days} days.",
        "Current data, soft deletes, change feed, shared blocks, transactions and vaulted copies.",
        ("No account attached by template", 0),
        ("Example 1 GiB/day", days),
        ("Example 10 GiB/day", 10 * days),
    )


def scenarios():
    return [*_monitoring(), *_alerts(), *_experiments(), *_projects(), *_labs(), *_versions()]


if __name__ == "__main__":
    print(json.dumps(scenarios(), indent=2))
