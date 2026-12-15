"""Translate deployment settings into operating quantities without assuming a price."""

import json
from decimal import Decimal
from pathlib import Path

import hcl2

ROOT = Path(__file__).resolve().parents[2]
MQ = "integration/logic-apps-standard/ibm-mq"
ARC = "hybrid/arc-enabled-kubernetes/adaptive-apps"
NSG = "networking/network-security-module"
XDR = "security/microsoft-defender-for-cloud/xdr"
CDC = "data/event-hubs-kafka/mainframe-cdc"
TIC = "security/zero-trust-network-firewall/tic-export"


def _load(source):
    text = (ROOT / source).read_text(encoding="utf-8-sig")
    return hcl2.loads(text) if source.endswith(".tf") else json.loads(text)


def _point(path, driver, scenario, quantity, unit, assumptions, source, exclusions):
    return dict(
        path=path,
        driver=driver,
        scenario=scenario,
        quantity=quantity,
        unit=unit,
        assumptions=assumptions,
        source=source,
        exclusions=exclusions,
    )


def _events():
    for path, name, file in [(CDC, "changes", "hub.tf"), (TIC, "pilot", "main.tf")]:
        source = f"{path}/terraform/{file}"
        (hub,) = [
            item["azurerm_eventhub"][name]
            for item in _load(source)["resource"]
            if name in item.get("azurerm_eventhub", {})
        ]
        if path == CDC:
            (retention,) = hub["retention_description"]
            if retention["cleanup_policy"] != "Delete":
                raise ValueError("Check CDC retention before estimating stored payload.")
            hours = retention["retention_time_in_hours"]
        else:
            hours = hub["message_retention"] * 24
        partitions = hub["partition_count"]
        for rate in (1, 100):
            scenario = "1 event/s" if rate == 1 else f"{rate} events/s"
            assumptions = f"1 KiB per event. Total rate across all partitions ({partitions}). {hours} hours of retention."
            exclusions = "Event overhead, replay, compression and existing namespace throughput."
            for driver, seconds, unit in (
                ("Ingress payload", 30 * 86400, "GiB/30 days"),
                ("Retained payload", hours * 3600, "GiB"),
            ):
                yield _point(
                    path,
                    driver,
                    scenario,
                    Decimal(rate * seconds) / (1024**2),
                    unit,
                    assumptions,
                    source,
                    exclusions,
                )


def _messages():
    source = MQ + "/workflow/mq-inbox/workflow.json"
    definition = _load(source)["definition"]
    trigger = definition["triggers"]["Poll"]
    if (
        trigger["recurrence"] != {"frequency": "Second", "interval": 1}
        or trigger["runtimeConfiguration"]["concurrency"]["runs"] != 1
    ):
        raise ValueError("Recheck sequential MQ polling.")
    actions = definition["actions"]
    calls = {}
    while actions:
        for name, action in actions.items():
            if action["type"] == "Http":
                calls[name] = action["inputs"]["method"]
        # Follow the success branch, never the error or empty-queue branches.
        (actions,) = [a["actions"] for a in actions.values() if a["type"] == "If"] or [{}]
    if calls != {
        "Browse": "GET",
        "Store": "PUT",
        "Readback": "GET",
        "Notify": "POST",
        "Acknowledge": "DELETE",
    }:
        raise ValueError("Check MQ operations per successful delivery.")
    for messages in (1000, 100000):
        yield _point(
            MQ,
            "Successful HTTP operations",
            f"{messages} messages",
            messages * len(calls),
            "calls/month",
            "One browse, receipt write and read, queue post and acknowledgement per message.",
            source,
            "Empty polls, retries, collisions, existing Standard plan and MQ license.",
        )


def _journal():
    source = ARC + "/dispatch.py"
    # Match event() serialization without importing the application's live Redis client.
    event = dict(
        event="00000000-0000-4000-8000-000000000001",
        previous="00000000-0000-4000-8000-000000000000",
        order="ORDER-0001",
        status="scheduled",
    )
    size = len(json.dumps(event, sort_keys=True, separators=(",", ":")).encode())
    for site, driver, unit_bytes, detail in [
        (
            "edge",
            "Pending event payload",
            size,
            f"{size}-byte compact JSON per local change, none acknowledged.",
        ),
        (
            "connected",
            "Stored digest payload",
            64,
            "64 ASCII bytes per accepted distinct event digest.",
        ),
    ]:
        for hours in (1, 24):
            yield _point(
                f"{ARC}/recipes/{site}",
                driver,
                f"{hours} h",
                unit_bytes * hours * 1000,
                "bytes",
                f"1,000 changes/hour. {detail}",
                source,
                "Keys, order heads, edge digests, persistence, replication, memory overhead and existing capacity.",
            )


def _connectors():
    source = NSG + "/terraform/main.tf"
    (setting,) = [
        x["azurerm_monitor_diagnostic_setting"]["nsg"]
        for x in _load(source)["resource"]
        if "nsg" in x.get("azurerm_monitor_diagnostic_setting", {})
    ]
    (rules,) = [x["rules"] for x in _load(NSG + "/terraform/rules.tf")["locals"] if "rules" in x]
    if (
        "var.log_analytics_workspace_id == null" not in setting["for_each"]
        or "keys(local.rules)" not in setting["for_each"]
    ):
        raise ValueError("Recheck optional NSG diagnostic destinations.")
    for label, count in [("No workspace", 0), ("Workspace supplied", len(rules))]:
        yield _point(
            NSG,
            "NSG diagnostics",
            label,
            count * len(setting["enabled_log"]),
            "category and NSG pairs",
            f"{count} of {len(rules)} NSGs export {len(setting['enabled_log'])} categories each.",
            source,
            "Log volume, retention, legacy flow logs and DDoS coverage.",
        )

    source = XDR + "/products.json"
    products = _load(source)
    for n in (1, len(products)):
        yield _point(
            XDR,
            "Product coverage",
            "1 source" if n == 1 else f"{n} sources",
            n,
            "product families",
            "One onboarded product or every mapped family. Product aliases count once.",
            source,
            "Entitlements, overlapping incidents and actual billable ingestion.",
        )


def scenarios():
    return [*_events(), *_messages(), *_journal(), *_connectors()]
