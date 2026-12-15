"""Monitoring, key management, messaging and operations inputs for a single starter."""

HOURS = 730
DAYS = 365 / 12


def row(service, fields, note, *gaps, basis="capacity"):
    return [(service, fields, basis, note)], list(gaps)


def example(service, fields, note, *gaps):
    return row(service, fields, "Example. " + note, *gaps, basis="example")


def monitoring(r, resources):
    workspaces = [v for v in resources if v["type"] == "azurerm_log_analytics_workspace"]
    if workspaces[0] != r:
        return [], []
    if len({v["region"] for v in workspaces}) != 1 or any(
        v["attrs"].get("sku") != "PerGB2018" for v in workspaces
    ):
        return [], ["Allocate log usage by workspace region, plan and shared billing allowance."]
    if any(v["type"] == "azurerm_sentinel_log_analytics_workspace_onboarding" for v in resources):
        return example(
            "Security_Sentinel",
            dict(SkuOrTier="Pay-as-you-go", IngestedGB=10),
            "10 GB per month on the Sentinel analysis meter only.",
            "Confirm classic or simplified billing and reconcile ingestion, analytics and retention. No separate Log Analytics charge is included.",
        )
    days = {v["attrs"].get("retention_in_days") for v in workspaces}
    gaps = [
        "Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance."
    ]
    if any(not isinstance(n, int) or n > 31 for n in days):
        gaps.append(
            "Check table-specific included retention and add chargeable retained GB-months."
        )
    return example(
        "Mgmt_LogAnalytics",
        dict(SkuOrTier="Pay-As-You-Go", IngestedGB=10),
        "10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.",
        *gaps,
    )


def map_resource(r, resources):
    t = r["type"].removeprefix("azurerm_")
    a, n = r["attrs"], r["count"]
    if t == "log_analytics_workspace":
        return monitoring(r, resources)
    if t == "application_insights":
        if "workspace_id" not in a or not any(
            v["type"] == "azurerm_log_analytics_workspace" for v in resources
        ):
            return [], [
                "Identify the Application Insights workspace and include any separate ingestion."
            ]
        return [], []
    if t == "application_insights_standard_web_test":
        seconds = a.get("frequency", 300)
        sites = a.get("geo_locations")
        # AzureRM 5.16.0 sends false when enabled is omitted. An unknown
        # expression also cannot establish a recurring charge.
        if a.get("enabled", False) is False:
            return [], ["Web test disabled by default. Price probe executions if enabled."]
        if a["enabled"] is True and seconds and sites:
            return row(
                "Mgmt_AppInsights",
                dict(AvailabilityTests=3600 * HOURS * len(sites) * n / seconds),
                f"Assume enabled checks every {seconds} seconds in {len(sites)} locations.",
                "Verify actual probe frequency, retries and test locations.",
            )
        return [], ["Confirm test enablement, frequency and probe locations before pricing."]
    if t == "key_vault" and a.get("sku_name") in ("standard", "premium"):
        return example(
            "Security_KeyVault",
            dict(SkuOrTier=a["sku_name"].title(), SecretOperations=10000 * n),
            "10,000 secret operations per vault per month.",
            "Measure key and secret operations by class, HSM key versions, renewals and rotations.",
        )
    if t == "key_vault_managed_hardware_security_module" and a.get("sku_name") == "Standard_B1":
        return row(
            "Security_KeyVaultManagedHsm",
            dict(SkuOrTier="Standard B1", InstanceHours=HOURS * n),
            "One full month per HSM pool.",
        )
    if t == "servicebus_namespace":
        sku = a.get("sku")
        if sku == "Standard":
            peers = [
                v for v in resources if v["type"] == r["type"] and v["attrs"].get("sku") == sku
            ]
            if peers[0] != r:
                return [], []
            return row(
                "Integration_ServiceBus",
                dict(SkuOrTier=sku, StandardBaseUnitHours=HOURS),
                "One Standard subscription base charge over 730 hours.",
                "Check existing subscription base charges, brokered connections and messaging operations.",
            )
        if sku == "Premium" and a.get("capacity") and a.get("premium_messaging_partitions", 1):
            units = n * a["capacity"] * a.get("premium_messaging_partitions", 1)
            return row(
                "Integration_ServiceBus",
                dict(SkuOrTier=sku, PremiumMessagingUnitHours=HOURS * units),
                f"Provisioned messaging units × hours = {units} × 730.",
                "Verify partitions, messaging unit scaling and replication traffic.",
            )
    if t == "iothub" and a.get("sku"):
        sku = a["sku"][0]
        if sku.get("name") in ("S1", "S2", "S3", "B1", "B2", "B3") and sku.get("capacity"):
            return row(
                "IoT_IoTHub",
                dict(SkuOrTier=sku["name"], Units=sku["capacity"] * n),
                "Configured IoT Hub units for one month.",
                "Confirm daily message size, count, device twins and peak throughput against the hub quota.",
            )
    if t == "iothub_dps" and a.get("sku") and a["sku"][0].get("name") == "S1":
        return example(
            "IoT_IoTHubDeviceProvisioningService",
            dict(SkuOrTier="S1", ProvisioningOperations1K=10 * n),
            "10,000 provisioning operations per service per month.",
            "Count registrations, retries and reprovisioning.",
        )
    if t in ("eventgrid_topic", "eventgrid_domain"):
        sharing = [
            other
            for other in resources
            if other["type"] in ("azurerm_eventgrid_topic", "azurerm_eventgrid_domain")
            and other["region"] == r["region"]
        ]
        if r != sharing[0]:
            return [], []
        count = sum(o["count"] for o in sharing)
        return example(
            "IoT_EventGrid",
            dict(SkuOrTier="Basic", Operations100K=10 * count),
            f"{count:,} million monthly operations in total. Apply the allowance once across topics and domains.",
            "Measure publish, delivery, filtering and retry operations. Check the shared free tier.",
        )
    if t == "notification_hub_namespace" and a.get("sku_name") in ("Basic", "Standard"):
        sku = a["sku_name"]
        return row(
            "Mobile_NotificationHubs",
            {"SkuOrTier": sku, sku + "Units": n},
            "One monthly unit per namespace.",
            "Check subscription sharing, push overages and private connectivity.",
        )
    if t == "app_configuration" and a.get("sku") in ("standard", "premium"):
        return row(
            "DeveloperTools_AppConfiguration",
            dict(SkuOrTier=a["sku"].title(), InstanceDays=n * DAYS),
            "One continuously provisioned store per instance.",
            "Confirm replicas, daily requests and snapshot overages.",
        )
    if t == "logic_app_integration_account" and a.get("sku_name") in (
        "Basic",
        "Standard",
        "Premium",
    ):
        return row(
            "IoT_LogicApps",
            dict(SkuOrTier="Integration Account " + a["sku_name"], IntegrationAccountUnits=n),
            "Integration account provisioned for one month.",
        )
    if t == "dashboard_grafana" and a.get("sku") == "Standard":
        return example(
            "Mgmt_Grafana",
            dict(SkuOrTier="Standard", GrafanaUsers=5 * n, GrafanaNodes=2 * n, HoursPerMonth=HOURS),
            "Five active users and two Standard nodes per workspace.",
            "Verify actual node count, redundancy, active users and connected data sources.",
        )
    if t == "monitor_workspace":
        return example(
            "Mgmt_Prometheus",
            dict(MetricSamplesIngestedMillions=100 * n),
            "100 million ingested metric samples per workspace per month.",
            "Measure active time series times scrapes per month. Add query samples and rule evaluations.",
        )
    if t == "automation_account":
        return example(
            "Mgmt_Automation",
            dict(JobRuntimeMinutes=1000 * n),
            "1,000 job minutes per month per account.",
            "Verify run durations, included minutes and any worker hosts.",
        )
    if t == "load_test":
        return example(
            "Starter_LoadTestVUH",
            dict(Quantity=100 * n),
            "One JMeter engine with 100 virtual users for one hour per resource each month. "
            "Usage only, as shown by the current Azure App Testing calculator.",
            "Apply the minimum per test run. Check the invoice before adding the separate "
            "USD 10 resource meter still listed in retail prices.",
        )
    if t == "batch_pool" and "ubuntu" in str(a.get("node_agent_sku_id")):
        pool = (a.get("fixed_scale") or [{}])[0]
        size = a.get("vm_size")
        count = pool.get("target_dedicated_nodes")
        if size and count:
            return row(
                "Compute_VM",
                dict(
                    SkuOrTier=size,
                    OperatingSystem="Linux",
                    InstanceCount=n * count,
                    HoursPerMonth=HOURS,
                ),
                "Dedicated Ubuntu batch nodes allocated continuously.",
                "Verify active node-hours and add disks, batch storage, IPs and any low-priority nodes.",
            )
    return None
