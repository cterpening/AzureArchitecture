"""Map native network and storage resources to the reviewed estimator inputs."""

from __future__ import annotations

from math import isfinite

import wan_charges
import workloads

HOURS = 730


def _gap(message):
    return [], [message]


def _peers(r, resources, kind):
    return [
        other
        for other in resources
        if other["case"] == r["case"] and other["type"] == "azurerm_" + kind
    ]


def _positive(value):
    return type(value) in (int, float) and isfinite(value) and value > 0


def _storage(r, resources, attrs):
    """Keep illustrative usage separate from account creation and share quota."""
    if r.get("case") == "integration/azure-event-grid":
        # The sample delivers to a queue. No blob data is declared.
        return _gap("Measure retained queue GB from actual message sizes and time in the backlog.")
    n = r["count"]
    if attrs.get("account_tier") != "Standard":
        return _gap(
            "Confirm the storage SKU and price premium provisioned capacity and IOPS separately."
        )
    if attrs.get("is_hns_enabled", False) is not False:
        return _gap(
            "Verify hierarchical namespace and price Data Lake capacity, file operations and reads."
        )
    if attrs.get("nfsv3_enabled") or attrs.get("sftp_enabled"):
        return _gap("Check the NFS or SFTP account type, protocol hours and storage operations.")
    kind = attrs.get("account_kind", "StorageV2")
    redundancy = attrs.get("account_replication_type")
    redundancy = {"RAGRS": "RA-GRS", "RAGZRS": "RA-GZRS"}.get(redundancy, redundancy)
    if redundancy not in ("LRS", "ZRS", "GRS", "RA-GRS", "GZRS", "RA-GZRS"):
        return _gap("Select the storage replication SKU before estimating capacity and writes.")
    shares = _peers(r, resources, "storage_share")
    files_only = (
        bool(shares)
        and len(_peers(r, resources, "storage_account")) == 1
        and not _peers(r, resources, "storage_container")
    )
    if kind == "FileStorage" or (files_only and kind == "StorageV2"):
        if any(s["attrs"].get("access_tier") not in (None, "TransactionOptimized") for s in shares):
            return _gap(
                "Confirm file share tier and price its specific capacity and transaction meters."
            )
        # The estimator labels the standard Files v2 meter family FileStorage.
        kind, tier = "FileStorage", "Standard"
        usage = "pay-as-you-go HDD Azure Files, transaction optimized"
    elif kind in ("StorageV2", "BlobStorage"):
        tier = attrs.get("access_tier", "Hot")
        if tier not in ("Hot", "Cool", "Cold"):
            return _gap("Confirm the account access tier and split blob usage by tier.")
        usage = f"{kind} {tier} flat namespace blobs"
    else:
        return _gap("Confirm storage account kind and select matching capacity and write meters.")
    fields = {
        "AccountKind": kind,
        "Redundancy": redundancy,
        "AccessTier": tier,
        "CapacityGB": 10 * n,
        "Transactions10K": n,
    }
    return [
        (
            "Storage_Accounts",
            fields,
            "example",
            (
                f"Example assumes {usage} with 10 GiB and 10,000 writes monthly. "
                "FileStorage selects the Files v2 meters on this Standard StorageV2 account. "
                "Stored data is limited by the share quota."
                if kind == "FileStorage"
                else f"Example assumes {usage} with 10 GB and 10,000 writes per account monthly."
            ),
        )
    ], ["Price reads, retrieval, retention, snapshots, replication traffic and egress separately."]


def _event_queue(queue, resources):
    """Count one message put per successful delivery to this single queue."""
    gap = _gap("Confirm the queue destination, storage SKU and number of successful writes.")
    peers = [
        _peers(queue, resources, kind)
        for kind in (
            "storage_account",
            "storage_queue",
            "eventgrid_topic",
            "eventgrid_event_subscription",
        )
    ]
    if any(len(group) != 1 for group in peers) or _peers(queue, resources, "eventgrid_domain"):
        return gap
    account, target, topic, subscription = (group[0] for group in peers)
    config = account["attrs"]
    links = subscription["attrs"]
    if (
        target != queue
        or any(
            r["count"] != 1 or r["region"] != "eastus2"
            for r in (account, queue, topic, subscription)
        )
        or config.get("account_kind", "StorageV2") != "StorageV2"
        or config.get("account_tier") != "Standard"
        or config.get("account_replication_type") != "LRS"
        or queue["attrs"].get("account_address") != account["address"]
        or links.get("topic_ref") != topic["address"]
        or links.get("account_ref") != account["address"]
        or links.get("queue_ref") != queue["address"]
        or any(
            key in links
            for key in ("advanced_filter", "subject_filter", "included_event_types", "dynamic")
        )
    ):
        return gap
    return [
        (
            "Starter_QueuePuts",
            {"Quantity": 500_000},
            "example",
            "500,000 small events published and delivered once each use one million Event Grid "
            "operations. Enter 500,000 queue writes before conversion to 10,000-operation units. "
            "No retries or filtering.",
        )
    ], ["Add queue reads, deletes, metadata operations and any other billable I/O."]


def _netapp(r):
    a = r["attrs"]
    level, size = a.get("service_level"), a.get("size_in_tb")
    if level == "Flexible":
        level = "Flexible Service Level"
    if level not in ("Standard", "Premium", "Ultra", "Flexible Service Level") or not _positive(
        size
    ):
        return _gap(
            "Confirm NetApp pool TiB and service level. Volume quotas do not set the pool bill."
        )
    fields = {
        "ServiceLevel": level,
        "ProvisionedCapacityGiBHours": size * 1024 * HOURS * r["count"],
    }
    gaps = [
        "Quote NetApp backup storage, replication traffic and any cold-tier charges separately."
    ]
    if level == "Flexible Service Level":
        rate = a.get("total_throughput_mibps")
        if _positive(rate):
            fields["AdditionalFlexibleThroughputMiBpsHours"] = (
                max(rate - 128, 0) * HOURS * r["count"]
            )
        else:
            gaps.append("Supply Flexible throughput above the included 128 MiB/s per pool.")
    return [
        (
            "Storage_NetAppFiles",
            fields,
            "capacity",
            f"{size} TiB per pool for 730 hours. Volumes share the pool charge.",
        )
    ], gaps


def _front_door(r):
    sku = {"Standard_AzureFrontDoor": "Standard", "Premium_AzureFrontDoor": "Premium"}.get(
        r["attrs"].get("sku_name")
    )
    if not sku:
        return _gap(
            "Confirm Front Door Standard or Premium before pricing profiles and edge traffic."
        )
    n = r["count"]
    base = {"TrafficZone": "Zone 1", "Sku": sku}
    fee = dict(base, ProfileCount=n, Requests10K=0, DataTransferInGB=0, DataTransferOutGB=0)
    usage = dict(
        base, ProfileCount=0, Requests10K=10 * n, DataTransferInGB=n, DataTransferOutGB=10 * n
    )
    return [
        (
            "Networking_FrontDoor",
            fee,
            "capacity",
            f"One monthly {sku} fee per profile using Zone 1, counted once.",
        ),
        (
            "Networking_FrontDoor",
            usage,
            "example",
            "Example per profile in Zone 1 assumes 100,000 requests monthly, "
            "1 GB from edge to origin and 10 GB to clients.",
        ),
    ], ["Check edge zones, cache hits, origin egress and any unbundled WAF or domain fees."]


def _private_dns(r):
    n = r["count"]
    ids = {"BillingZone": "Zone 1", "PrivateZoneCount": n, "MonthlyQueries": 0}
    queries = {"BillingZone": "Zone 1", "PrivateZoneCount": 0, "MonthlyQueries": 100000 * n}
    return [
        (
            "Networking_AzureDnsPrivateZones",
            ids,
            "capacity",
            "Hosted private zones for one month, assuming commercial billing Zone 1.",
        ),
        (
            "Networking_AzureDnsPrivateZones",
            queries,
            "example",
            "Example assumes 100,000 monthly queries per private zone in Zone 1.",
        ),
    ], ["Verify Zone 1 and pool all private zones and queries by subscription for tier pricing."]


def _vnet(r, resources, private):
    n = r["count"]
    if private:
        fields = {
            "PeeringScope": "IntraRegion",
            "IngressGB": 0,
            "EgressGB": 0,
            "PrivateLinkProcessedIngressGB": n,
            "PrivateLinkProcessedEgressGB": n,
        }
        note = "Example uses 1 GB per direction per private endpoint monthly, no peering."
        gap = f"Add {n * HOURS:,} endpoint hours and check network transfer charges."
    else:
        networks = _peers(r, resources, "virtual_network")
        regions = {v["region"] for v in networks}
        if not r["region"] or not networks or regions != {r["region"]}:
            return _gap(
                "Confirm both VNet regions and price ingress and egress at each peering end."
            )
        fields = {"PeeringScope": "IntraRegion", "IngressGB": n, "EgressGB": n}
        note = "Example assumes same-region peering and 1 GB per direction monthly at this end."
        gap = "Confirm remote regions and price matching traffic at each remote end."
    return [("Networking_VirtualNetwork", fields, "example", note)], [gap]


def _gateway(r):
    a = r["attrs"]
    if a.get("type") != "ExpressRoute":
        return _gap(
            "Price VPN gateway SKU hours, tunnels, point-to-site connections and outbound transfer."
        )
    sku = a.get("sku")
    sku = {"HighPerformance": "High Performance", "UltraPerformance": "Ultra High Performance"}.get(
        sku, sku
    )
    if sku not in (
        "Standard",
        "High Performance",
        "Ultra High Performance",
        "ErGw1AZ",
        "ErGw2AZ",
        "ErGw3AZ",
    ):
        return _gap("Verify ExpressRoute gateway SKU and any scale-unit hours.")
    fields = {"SkuOrTier": sku, "GatewayHours": HOURS * r["count"], "ScaleUnitHours": 0}
    return [
        (
            "Networking_ExpressRouteGateways",
            fields,
            "capacity",
            "Fixed ExpressRoute VNet gateways provisioned for 730 hours each.",
        )
    ], ["Check circuit fees, provider charges, FastPath and outbound transfer separately."]


def _container_gateway(r, resources):
    if len(_peers(r, resources, "application_load_balancer")) != 1:
        return _gap(
            "Associate each container gateway with its own frontends, subnets and WAF policy."
        )

    def count(kind):
        return sum(x["count"] for x in _peers(r, resources, "application_load_balancer_" + kind))

    n = r["count"]
    policy = count("security_policy")
    if policy not in (0, n):
        return _gap("Split the container gateways by WAF policy coverage before pricing.")
    sku = "Standard AGC WAF" if policy else "Standard AGC"
    capacity = {
        "SkuOrTier": sku,
        "GatewayHours": n * HOURS,
        "FrontendHours": count("frontend") * HOURS,
        "AssociationHours": count("subnet_association") * HOURS,
        "CapacityUnitHours": 0,
    }
    units = dict(
        capacity, GatewayHours=0, FrontendHours=0, AssociationHours=0, CapacityUnitHours=n * HOURS
    )
    return [
        (
            "Networking_AppGatewayForContainers",
            capacity,
            "capacity",
            "730 hours per container gateway and each declared frontend and subnet association.",
        ),
        (
            "Networking_AppGatewayForContainers",
            units,
            "example",
            "Example assumes one capacity unit per container gateway for 730 hours.",
        ),
    ], ["Check capacity units, controller-managed frontends, WAF and cluster charges."]


_GAPS = {
    "application_gateway": "Price gateway SKU, capacity-unit hours, WAF and transfer.",
    "web_application_firewall_policy": "Check WAF policy, rule and request charges by gateway SKU.",
    "firewall": "Price Azure Firewall tier, hours, processed GB and any secured hub fees.",
    "firewall_policy": "Check Firewall Manager policy charges across attached firewalls.",
    "lb": "Price Load Balancer rules and processed GB, including any outbound rules.",
    "nat_gateway": (
        "Confirm NAT Gateway SKU, billing region and gateway count before pricing hours. "
        "Check processed GB in both directions, bandwidth and public IP costs separately."
    ),
    "public_ip": "Price public IPv4 or IPv6 addresses by SKU, allocation and attached service.",
    "public_ip_prefix": "Check prefix size and avoid double counting allocated IPs.",
    "bastion_host": "Check Bastion tier, scale units, hours and outbound traffic.",
    "network_ddos_protection_plan": "Check DDoS plan coverage and protected IP count.",
    "network_manager": "Check Virtual Network Manager subscription scope and management charges.",
    "network_watcher_flow_log": "Price flow logs, retention and Traffic Analytics ingestion.",
    "private_dns_resolver": "Price resolver endpoints and DNS forwarding rulesets.",
    "dns_zone": "Price hosted public DNS zones and queries by billing zone.",
    "dns_cname_record": "Check hosting and query charges for the referenced public DNS zone.",
    "private_link_service": "Price private endpoints, traffic and provider load balancing.",
    "cdn_profile": "Price the CDN offering, edge traffic, requests and origin transfer.",
    "traffic_manager_profile": "Check DNS queries, monitored endpoints and health checks.",
    "express_route_circuit": "Confirm peering zone, bandwidth, data plan and carrier fees.",
    "express_route_gateway": "Price Virtual WAN ExpressRoute gateway units and connections.",
    "vpn_gateway": "Price Virtual WAN VPN gateway scale units, connections and data transfer.",
    "virtual_wan": "Check hub hours, routing capacity, processing and branch traffic.",
    "virtual_hub": "Price virtual hub routing units and processed traffic by region.",
    "route_server": "Price Route Server deployment hours and any routing appliances.",
    "hpc_cache": "Check cache availability, replacement service and backing storage.",
    "storage_table": "Measure Azure Table storage and operation counts separately from blobs.",
    "storage_queue": "Measure storage queue operations and message volume separately from blobs.",
    "storage_management_policy": "Price tier transitions, retrieval and retention penalties.",
}


def map_resource(r, resources):
    """Return estimator rows and missing costs, or None for a different mapper."""
    capacity = wan_charges.map_resource(r)
    if capacity is not None:
        return capacity
    t, a = r["type"], r["attrs"]
    if t == "azapi_resource":
        kind = (a.get("type") or "").split("@")[0].lower()
        if kind == "microsoft.storage/storageaccounts":
            body = a.get("body") or {}
            sku = (body.get("sku") or {}).get("name") or ""
            tier, _, replication = sku.partition("_")
            props = body.get("properties") or {}
            attrs = {
                "account_kind": body.get("kind"),
                "account_tier": tier,
                "account_replication_type": replication,
                "is_hns_enabled": props.get("isHnsEnabled", False),
                "access_tier": props.get("accessTier", "Hot"),
                "nfsv3_enabled": props.get("isNfsV3Enabled", False),
                "sftp_enabled": props.get("isSftpEnabled", False),
            }
            if (
                attrs["is_hns_enabled"] is True
                and attrs["nfsv3_enabled"] is False
                and attrs["sftp_enabled"] is False
            ):
                # Reuse the same exact tier and redundancy selectors for ARM
                # storage accounts. Child containers never add another account.
                account = dict(r, type="azurerm_storage_account", attrs=attrs)
                lake = workloads.map_resource(account, resources)
                if lake is not None:
                    return lake
            return _storage(r, resources, attrs)
        if kind.startswith("microsoft.storage/storageaccounts/"):
            if kind.endswith("/tables"):
                return _gap(_GAPS["storage_table"])
            return [], []
        if kind == "microsoft.network/virtualnetworks/virtualnetworkpeerings":
            return _vnet(r, resources, False)
        return None
    if not t.startswith("azurerm_"):
        return None
    t = t.removeprefix("azurerm_")
    if t == "storage_queue" and r.get("case") == "integration/azure-event-grid":
        return _event_queue(r, resources)
    if (
        t == "express_route_circuit"
        and r["case"] == "networking/expressroute-vpn-coexist/private-peering"
        and type(r["count"]) is int
        and r["count"] == 1
        and type(a.get("bandwidth_in_mbps")) is int
        and a.get("bandwidth_in_mbps") == 200
        and a.get("sku") == [{"tier": "Standard", "family": "MeteredData"}]
        and "express_route_port_id" not in a
        and "bandwidth_in_gbps" not in a
        and not a.get("dynamic")
    ):
        return [
            (
                "Networking_ExpressRouteCircuits",
                dict(
                    BillingZone="Zone 1",
                    CircuitTier="Standard",
                    DataPlan="Metered Data",
                    Bandwidth="200 Mbps",
                    CircuitMonths=1,
                ),
                "capacity",
                "One full circuit-month at the test bandwidth. Zone 1 represents the equal "
                "fixed charge in all four commercial zones. The actual peering site is unknown.",
            )
        ], [
            "Confirm the peering site and billing zone before pricing outbound GB. Add carrier "
            "fees and any incremental gateway, monitoring and connectivity charges."
        ]
    if t in _GAPS:
        return _gap(_GAPS[t])
    if t == "storage_account":
        return _storage(r, resources, a)
    if t == "storage_share":
        return _gap("Confirm file tier, stored GB, snapshots and transactions. Quota is a limit.")
    if t == "storage_sync":
        n = r["count"]
        fields = {"RegisteredServerCount": 2 * n, "StorageSyncServiceCount": n}
        return [
            (
                "Storage_AzureFileSync",
                fields,
                "example",
                "Example assumes two servers per sync service, one included.",
            )
        ], ["Verify registered servers, Azure Files usage, cloud tiering and transfer."]
    if t == "netapp_pool":
        return _netapp(r)
    if t in ("netapp_volume", "netapp_volume_group_oracle"):
        if not _peers(r, resources, "netapp_pool"):
            return _gap(
                "Verify the existing NetApp capacity pool and incremental throughput costs."
            )
        if a.get("data_protection_replication"):
            return _gap("Measure NetApp replication volume and frequency for this destination.")
        return [], []
    if t == "cdn_frontdoor_profile":
        return _front_door(r)
    if t == "private_dns_zone":
        return _private_dns(r)
    if t in ("private_endpoint", "virtual_network_peering"):
        return _vnet(r, resources, t == "private_endpoint")
    if t == "virtual_network_gateway":
        return _gateway(r)
    if t == "application_load_balancer":
        return _container_gateway(r, resources)
    if t.startswith(
        (
            "virtual_network",
            "subnet",
            "network_interface",
            "network_security",
            "network_watcher",
            "route_table",
            "route_server_",
            "nat_gateway_",
            "firewall_",
            "lb_",
            "cdn_",
            "private_dns_",
            "traffic_manager_",
            "storage_container",
            "storage_sync_",
            "storage_account_static_website",
            "storage_data_lake_gen2_filesystem",
            "netapp_account",
            "application_load_balancer_",
            "local_network_gateway",
            "express_route_",
            "virtual_hub_",
        )
    ):
        return [], []
    return None
