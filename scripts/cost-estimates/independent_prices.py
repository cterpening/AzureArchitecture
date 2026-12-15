"""Recalculate published starter charges directly from the pinned public USD schedules."""

from collections import defaultdict
from dataclasses import dataclass
from decimal import Decimal as D

import batch
import calculator_coverage as checks
import profiles
import publish

# Only the input combinations in the published examples are supported.
STARTERS = {name: fields for name, *fields in profiles.PROFILES}
# Direct inventory quantities, in the indicated units unless a divisor is given.
DIRECT = {
    ("AI_Language", "Standard"): ("TextRecords", "Standard Text Records", "1K", 1000),
    ("AI_Vision", "S1 Image Analysis Group 1"): (
        "ImageTransactions",
        "Image Analysis Group 1 Transactions",
        "1K",
        1000,
    ),
    ("Analytics_DataShare", ""): ("DatasetSnapshots", "Dataset Snapshots", "1"),
    ("Containers_AKS", "Standard"): ("UptimeSlaHours", "Standard Uptime SLA", "1 Hour"),
    ("DeveloperTools_AppConfiguration", "Standard"): ("InstanceDays", "Standard Instance", "1/Day"),
    ("Integration_ServiceBus", "Standard"): (
        "StandardBaseUnitHours",
        "Standard Base Unit",
        "1/Hour",
    ),
    ("Integration_ServiceBus", "Premium"): (
        "PremiumMessagingUnitHours",
        "Premium Messaging Unit",
        "1/Hour",
    ),
    ("IoT_EventGrid", "Basic"): ("Operations100K", "Standard Operations", "100K"),
    ("IoT_IoTHub", "S1"): ("Units", "S1 Unit", "1/Month"),
    ("IoT_IoTHubDeviceProvisioningService", "S1"): (
        "ProvisioningOperations1K",
        "S1 Operations",
        "1K",
    ),
    ("IoT_LogicApps", "Integration Account Basic"): (
        "IntegrationAccountUnits",
        "Basic Unit",
        "1/Month",
    ),
    ("Mgmt_AppInsights", ""): ("AvailabilityTests", "Standard Web Test Execution", "1"),
    ("Mgmt_Automation", ""): ("JobRuntimeMinutes", "Basic Runtime", "1 Minute"),
    ("Mgmt_LogAnalytics", "Pay-As-You-Go"): ("IngestedGB", "Analytics Logs Data Ingestion", "1 GB"),
    ("Mgmt_Prometheus", ""): (
        "MetricSamplesIngestedMillions",
        "Metrics ingestion Metric samples",
        "10M",
        10,
    ),
    ("Mobile_NotificationHubs", "Standard"): ("StandardUnits", "Standard Unit", "1/Month"),
    ("Security_Sentinel", "Pay-as-you-go"): ("IngestedGB", "Pay-as-you-go Analysis", "1 GB"),
    ("Web_WebPubSub", "Standard"): ("UnitDays", "Standard Unit", "1/Day"),
}


@dataclass(frozen=True)
class Charge:
    region: str
    meter: str
    unit: str
    bands: tuple[tuple[D, D], ...]
    meter_id: str

    @property
    def monthly(self):
        return sum((qty * rate for qty, rate in self.bands), D(0))

    @property
    def reported_bands(self):
        # API Management reports operations after subtracting the included calls.
        if self.meter == "Consumption Calls":
            return tuple((qty, rate) for qty, rate in self.bands if rate)
        return self.bands


def split_bands(quantity, prices):
    """Split a quantity over increasing lower bounds. Include zero-priced consumption."""
    if not prices or min(prices) != 0:
        raise ValueError("Missing base tier")
    remaining = quantity
    billed = []
    for lower in sorted(prices, reverse=True):
        if lower < remaining:
            billed.append((remaining - lower, prices[lower]))
            remaining = lower
    return tuple(reversed(billed))


class Catalog:
    """Resolve a single regional meter before applying any price bands."""

    def __init__(self, *, pilot=False, supplemental=None):
        path = (
            publish.ROOT / batch.PILOT / publish.DETAIL.parent / "retail.csv"
            if pilot
            else publish.CAT / "cost-rates.csv"
        )
        self.rates = defaultdict(list)
        self.machines = defaultdict(set)
        records = checks.read_csv(path)
        if supplemental is not None:
            records.extend(checks.read_csv(supplemental))
        for r in records:
            if r["currencyCode"] != "USD" or r["type"] != "Consumption":
                raise ValueError(f"Unsupported retail schedule: {r}")
            for key in ("tierMinimumUnits", "unitPrice"):
                value = D(r[key])
                if not value.is_finite() or value < 0:
                    raise ValueError(f"Invalid {key} for {r['meterName']}")
                r[key] = value
            self.rates[r["armRegionName"], r["meterName"], r["unitOfMeasure"]].append(r)
            if r["serviceName"] == "Virtual Machines":
                os_name = "Windows" if "Windows" in r["productName"] else "Linux"
                self.machines[r["armRegionName"], r["armSkuName"], os_name].add(
                    (r["meterName"], r["productName"])
                )

    def monthly(self, row):
        return sum((c.monthly for c in self.charges(row)), D(0))

    def charges(self, row):
        attrs = {k: v for k, v in row.items() if v != "" and k not in checks.LABELS}
        service = attrs.pop("ServiceId")
        if attrs.pop("Currency") != "USD":
            raise ValueError("Expected USD")
        zones = [k for k in ("Region", "TrafficZone", "BillingZone") if k in attrs]
        if len(zones) != 1:
            raise ValueError(f"Expected one region or zone for {service}")
        region = attrs.pop(zones[0])
        sku = next((attrs.pop(k) for k in ("SkuOrTier", "Sku", "Tier") if k in attrs), "")
        lines = []

        def qty(field):
            value = D(str(attrs.pop(field)))
            if not value.is_finite() or value < 0:
                raise ValueError(f"Invalid quantity for {service}.{field}")
            return value

        def bill(quantity, meter, unit, divisor=1, *, location=region, keep_zero=False, **filters):
            if isinstance(quantity, str):
                quantity = qty(quantity)
            # A zero overage after an allowance remains a priced meter. Unused optional
            # inputs (such as 0 private queries on a zone-only row) produce no meter.
            if not quantity and not keep_zero:
                return
            key = location, meter, unit
            rows = [
                r for r in self.rates.get(key, ()) if all(r[k] == v for k, v in filters.items())
            ]
            ids = {(r["meterId"], r["skuId"], r["productId"]) for r in rows}
            prices = {r["tierMinimumUnits"]: r["unitPrice"] for r in rows}
            if len(ids) != 1 or len(prices) != len(rows):
                raise ValueError(f"Missing or ambiguous {service} meter: {key} {filters}")
            bands = split_bands(quantity / divisor, prices)
            lines.append(Charge(location, meter, unit, bands, rows[0]["meterId"]))

        def require(field, expected):
            if attrs.pop(field, None) != expected:
                raise ValueError(f"Unsupported {service}.{field}, expected {expected}")

        if service in STARTERS and not sku:
            name, product, tier, meter, unit, *override = STARTERS[service]
            bill(
                "Quantity",
                meter,
                unit,
                {"1K": 1_000, "10K": 10_000}.get(unit, 1),
                location=override[0] if override else region,
                serviceName=name,
                productName=product,
                skuName=tier,
            )
        elif (service, sku) in DIRECT:
            bill(*DIRECT[service, sku])
        elif service == "Compute_VM":
            os_name = attrs.pop("OperatingSystem")
            candidates = self.machines.get((region, sku, os_name), ())
            if len(candidates) != 1:
                raise ValueError(f"Missing or ambiguous VM: {region} {sku} {os_name}")
            meter, product = next(iter(candidates))
            bill(
                qty("InstanceCount") * qty("HoursPerMonth"),
                meter,
                "1 Hour",
                productName=product,
                armSkuName=sku,
            )
        elif service == "Web_AppServiceLinux":
            require("OperatingSystem", "Linux")
            meter = {"B1": "B1", "S1": "S1 App", "P1v3": "P1 v3 App", "I1v2": "I1 v2 App"}[sku]
            bill(qty("InstanceCount") * qty("HoursPerMonth"), meter, "1 Hour")
        elif service == "Storage_Accounts" and not sku:
            name = attrs.pop("Redundancy")
            kind = attrs.pop("AccountKind")
            if kind == "StorageV2":
                require("AccessTier", "Hot")
                product = "General Block Blob v2"
                name = "Hot " + name
            elif kind == "FileStorage":
                require("AccessTier", "Standard")
                product = "Files v2"
            else:
                raise ValueError(f"Unexpected Storage kind {kind}")
            bill("CapacityGB", name + " Data Stored", "1 GB/Month", productName=product)
            bill("Transactions10K", name + " Write Operations", "10K", productName=product)
        elif service == "Security_KeyVault":
            bill("SecretOperations", "Operations", "10K", 10000, skuName=sku)
        elif service == "Networking_AzureDnsPrivateZones" and not sku:
            bill("PrivateZoneCount", "Private Zone", "1")
            bill("MonthlyQueries", "Private Queries", "1M", 1000000)
        elif service == "Networking_VirtualNetwork" and not sku:
            require("PeeringScope", "IntraRegion")
            for direction in ("Ingress", "Egress"):
                bill(direction + "GB", "Intra-Region " + direction, "1 GB", location="Global")
                field = "PrivateLinkProcessed" + direction + "GB"
                if field in attrs:
                    bill(field, "Standard Data Processed - " + direction, "1 GB", location="Global")
        elif service == "Containers_ACR":
            bill("RegistryUnitDays", sku + " Registry Unit", "1/Day")
            if "ReplicationUnitDays" in attrs:
                bill("ReplicationUnitDays", sku + " Registry Replication Unit", "1/Day")
        elif service == "Networking_FrontDoor":
            bill("ProfileCount", sku + " Base Fees", "1/Month")
            bill("Requests10K", sku + " Requests", "10K")
            bill("DataTransferInGB", sku + " Data Transfer In", "1 GB")
            bill("DataTransferOutGB", sku + " Data Transfer Out", "1 GB")
        elif service == "Analytics_EventHubs":
            hours = qty("ThroughputUnits") * qty("HoursPerMonth")
            bill(hours, sku + " Throughput Unit", "1 Hour")
            if {"Yes": True, "No": False}[attrs.pop("CaptureEnabled")]:
                bill(hours, sku + " Capture", "1 Hour")
        elif service == "DB_CosmosDB" and sku == "Provisioned":
            meter = {"Yes": "100 Multi-master RU/s", "No": "100 RU/s"}[
                attrs.pop("MultiRegionWrites")
            ]
            bill(qty("ProvisionedRUBlocks") * qty("HoursPerMonth"), meter, "1/Hour")
        elif service == "DB_CosmosDB" and sku == "Serverless":
            bill("ServerlessRUsMillions", "1M RUs", "1M")
            bill("StorageGB", "Data Stored", "1 GB/Month")
        elif service == "Web_ApiManagement" and sku == "Developer":
            require("TierFamily", "Classic")
            bill(qty("Units") * qty("HoursPerMonth"), "Developer Unit", "1 Hour")
        elif service == "Web_ApiManagement" and sku == "Consumption":
            require("TierFamily", "Consumption")
            bill("MonthlyApiOperations", "Consumption Calls", "10K", 10000)
        elif service == "AI_CognitiveSearch":
            meter = {"Basic": "Basic Unit", "S1": "Standard S1 Unit"}[sku]
            bill(
                qty("PartitionCount") * qty("ReplicaCount") * qty("HoursPerMonth"), meter, "1 Hour"
            )
        elif service == "Analytics_StreamAnalytics":
            bill(qty("StreamingUnits") * qty("HoursPerMonth"), sku + " Streaming Unit", "1 Hour")
        elif service == "Storage_NetAppFiles" and not sku:
            bill(
                "ProvisionedCapacityGiBHours", attrs.pop("ServiceLevel") + " Capacity", "1 GiB/Hour"
            )
        elif service == "Analytics_Databricks":
            meter = f"{sku} {attrs.pop('WorkloadType')} DBU"
            bill(qty("DBUPerHour") * qty("HoursPerMonth"), meter, "1 Hour")
        elif service == "DB_SqlDatabase":
            require("ComputeModel", "vCore")
            product = {
                "General Purpose": "SQL Database Single/Elastic Pool General Purpose - Compute Gen5",
                "Hyperscale": "SQL Database SingleDB/Elastic Pool Hyperscale - Compute Gen5",
            }[sku]
            bill(
                qty("ComputeVcores") * qty("HoursPerMonth"), "vCore", "1 Hour", productName=product
            )
        elif service == "DB_SqlManagedInstance" and not sku:
            require("ComputeProfile", "General Purpose Gen5")
            for key in ("StorageRedundancy", "LTRBackupRedundancy", "PITRBackupRedundancy"):
                require(key, "LRS")
            if qty("StorageGBMonths") or qty("ZoneRedundantVCoreHours"):
                raise ValueError("Unexpected SQL Managed Instance extras")
            bill("ComputeVCoreHours", "vCore", "1 Hour", serviceName="SQL Managed Instance")
        elif service in {"Containers_ACI", "IoT_LogicApps"} and sku == "Standard":
            name, unit = (
                ("Container Instances", "1 GB Hour")
                if service == "Containers_ACI"
                else ("Logic Apps", "1 GiB Hour")
            )
            bill("VcpuHours", "Standard vCPU Duration", "1 Hour", serviceName=name)
            bill("MemoryGBHours", "Standard Memory Duration", unit, serviceName=name)
        elif service == "Mgmt_Grafana":
            bill("GrafanaUsers", sku + " User", "1/Month")
            bill(qty("GrafanaNodes") * qty("HoursPerMonth"), sku + " Node", "1/Hour")
        elif service == "Web_StaticWebApps" and sku == "Standard App":
            require("UsageUnit", "months")
            bill("UsageQuantity", sku, "1/Month")
        elif service == "Networking_AppGatewayForContainers" and sku == "Standard AGC WAF":
            bill("GatewayHours", "Standard AGC", "1 Hour")
            bill("FrontendHours", "Standard Frontend", "1 Hour")
            bill("AssociationHours", "Standard Association", "1 Hour")
            bill(
                "CapacityUnitHours",
                "Standard Capacity Units",
                "1/Hour",
                productName="Application Gateway for Containers WAF",
            )
        elif service in {"DB_MySQL", "DB_PostgreSQL"} and not sku:
            require("ComputeProfile", "Burstable B1ms")
            name = "Azure Database for " + service.removeprefix("DB_")
            bill("ComputeUnitHours", "B1MS", "1 Hour", serviceName=name)
            if service == "DB_PostgreSQL":
                require("StorageProfile", "Standard")
                bill("StorageGBMonths", "Storage Data Stored", "1 GB/Month")
            else:
                require("StorageRedundancy", "LRS")
                require("IOBillingModel", "Provisioned IOPS")
        elif service == "Networking_ExpressRouteCircuits" and not sku:
            require("CircuitTier", "Standard")
            require("DataPlan", "Metered Data")
            require("Bandwidth", "200 Mbps")
            bill(
                "CircuitMonths",
                "Standard Metered Data 200 Mbps Circuit",
                "1/Month",
                productName="ExpressRoute",
                skuName="200 Mbps Metered Data",
            )
        elif service == "Networking_ExpressRouteGateways":
            if qty("ScaleUnitHours"):
                raise ValueError("Unexpected gateway scale units")
            bill("GatewayHours", sku + " Gateway", "1 Hour")
        elif service == "Storage_AzureFileSync" and not sku:
            bill(
                max(0, qty("RegisteredServerCount") - qty("StorageSyncServiceCount")),
                "Standard Server",
                "1/Month",
                keep_zero=True,
            )
        elif service == "Web_SignalR" and sku == "Standard":
            days = qty("UnitDays")
            bill(days, "Standard Unit", "1/Day")
            bill(max(0, qty("MessagesMillions") - days), "Standard Message", "1M", keep_zero=True)
        else:
            raise ValueError(f"No public check for {service} {sku}")
        if attrs:
            raise ValueError(f"Unused {service} inputs: {attrs}")
        return lines
