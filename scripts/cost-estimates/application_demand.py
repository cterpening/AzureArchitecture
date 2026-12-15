"""Translate example app traffic and installed capacity into quantities for sizing."""

from decimal import Decimal

import inventory


def resource(path, kind):
    folder = path + "/terraform"
    items = inventory.extract(path, folder, inventory.parse(folder))[0]
    (item,) = [r for r in items if r["type"] == "azurerm_" + kind]
    return folder + "/" + item["file"], item["attrs"]


def scenarios():
    rows = []

    def pair(path, kind, driver, unit, inputs, exclusions, points):
        source, attrs = resource(path, kind)
        for scenario, quantity in points(attrs):
            rows.append(
                dict(
                    path=path,
                    driver=driver,
                    scenario=scenario,
                    quantity=quantity,
                    unit=unit,
                    assumptions=inputs,
                    source=source,
                    exclusions=exclusions,
                )
            )

    pair(
        "ai-ml/azure-bot-service",
        "bot_channels_registration",
        "Additional bot hosting",
        "instance-hours/month",
        "The F0 registration references a placeholder endpoint. Compare spare hosting with one dedicated instance.",
        "Existing plan costs, host SKU, channels and telemetry.",
        lambda _: [("Spare capacity", 0), ("One new instance", 730)],
    )

    pair(
        "ai-ml/cognitive-services",
        "cognitive_account",
        "Image analysis input",
        "images/month",
        "Illustrative single operation on ten distinct images per client batch for the S0 account.",
        "API choice, transaction conversion, retries and other features.",
        lambda _: [(f"{batches} batches", 10 * batches) for batches in (1000, 10000)],
    )

    pair(
        "compute/azure-hpc-cache",
        "hpc_cache",
        "Working set for migration",
        "GB",
        "Compare hot data at half and twice the legacy cache size. Use the template's GB unit.",
        "Replacement service, measured throughput, IOPS, hit rate and back-end capacity.",
        lambda cache: [
            ("Half of legacy capacity", Decimal(cache["cache_size_in_gb"]) / 2),
            ("Twice legacy capacity", 2 * cache["cache_size_in_gb"]),
        ],
    )

    pair(
        "compute/azure-kubernetes-fleet",
        "kubernetes_fleet_manager",
        "Incremental member nodes",
        "node-hours/month",
        "Assume two member clusters with spare capacity or one additional worker per member for 730 hours.",
        "Existing nodes, hub changes, SKU, disks and networking.",
        lambda _: [("Members fit", 0), ("Two more workers", 2 * 730)],
    )

    pair(
        "data/azure-purview",
        "purview_account",
        "Source scanning time",
        "scan-hours/month",
        "One hypothetical source. Thirty minutes per completed scan. Count elapsed time before any billing conversion.",
        "Account model, actual processing units, governed assets, data map and retries.",
        lambda _: [("Four scans", 2), ("Thirty scans", 15)],
    )

    for field, worker_field, unit in [
        ("coordinator_vcore_count", "node_vcores", "vCores"),
        ("coordinator_storage_quota_in_mb", "node_storage_quota_in_mb", "MB"),
    ]:
        pair(
            "database/cosmos-db-postgresql",
            "cosmosdb_postgresql_cluster",
            "Migration inventory in " + unit,
            unit,
            "Coordinator and configured workers. The legacy example is below the multi-node limits.",
            "Deployment eligibility, supported target size, HA replicas and pricing.",
            lambda cluster: [
                ("Coordinator", cluster[field]),
                ("All workers", cluster["node_count"] * cluster[worker_field]),
            ],
        )

    pair(
        "database/cosmos-mongodb",
        "cosmosdb_account",
        "Provisioned throughput for comparison",
        "RU/s-hours",
        "Assume fixed manual throughput for 730 hours in one region. Count one shared or dedicated allocation.",
        "Actual throughput mode, serverless usage, indexes, storage and eligibility for free capacity.",
        lambda _: [(f"{ru} RU/s", ru * 730) for ru in (400, 4000)],
    )

    pair(
        "database/mariadb",
        "mariadb_server",
        "Storage for migration",
        "MB at month end",
        "Start with the legacy configured MB and assume constant net growth for thirty days.",
        "Actual data size, overhead, backup copies, IOPS and target SKU.",
        lambda server: [
            (f"{growth} MB/day", server["storage_mb"] + 30 * growth) for growth in (10, 100)
        ],
    )

    pair(
        "integration/azure-communication-services",
        "communication_service",
        "Voice participation",
        "participant-minutes/month",
        "Two participants remain connected for ten minutes each per hypothetical call.",
        "PSTN routing, destination rates, recordings, SMS and taxes.",
        lambda _: [(f"{calls} calls", 2 * 10 * calls) for calls in (100, 10000)],
    )

    pair(
        "web/static-website",
        "static_web_app",
        "Static content transfer",
        "GB/month",
        "One million delivered bytes per completed page load after compression and caching. Decimal GB.",
        "API calls, build time, Free plan limits and any upgrade.",
        lambda _: [(f"{loads} page loads", Decimal(loads) / 1000) for loads in (10000, 200000)],
    )
    return rows
