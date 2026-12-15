"""Billing inputs for the 16 cases previously represented by operating quantities alone."""

from dataclasses import dataclass
from decimal import Decimal as D

from sizing import FACTORS as SIZES

BASES = ("standalone", "incremental")
# Usage scenarios scale the medium point. Fixed capacity has a separate shared case.
EAST, EAST2 = "eastus", "eastus2"


@dataclass(frozen=True)
class Meter:
    id: str
    unit: str
    factor: str = "1"
    sku: str | None = None
    region: str | None = None


@dataclass(frozen=True)
class Item:
    key: str
    unit: str
    hint: str
    meters: tuple[Meter, ...] = ()
    medium: str | None = None
    shared: str | None = None
    prior: bool = False
    whole: bool = False

    def sample(self, basis, size):
        if size is None or self.medium is None:
            return None
        if self.shared is not None:
            return D(self.medium if basis == "standalone" else self.shared)
        return D(self.medium) * SIZES[size]


@dataclass(frozen=True)
class Profile:
    path: str
    region: str
    scope: str
    items: tuple[Item, ...]


def external(key, unit, hint):
    return Item(key, unit, hint)


def usage(key, unit, hint, medium, *meters, prior=False, whole=False):
    return Item(key, unit, hint, meters, medium=medium, prior=prior, whole=whole)


def capacity(key, unit, hint, standalone, *meters, shared="0"):
    return Item(key, unit, hint, meters, medium=standalone, shared=shared)


def monitoring(region=EAST2):
    # Both meters are workspace-specific. Additional retained GB-months are after grants.
    logs, retention = {
        EAST: ("ffbd06c0-e72e-42b6-b612-f03144b476df", "05bac6df-17ab-48ba-bf46-450c59ad0780"),
        EAST2: ("ec00a25a-ab14-4b7b-a94f-66581f123295", "cbdc2b70-dd7e-4840-bb94-e314bfa53828"),
    }[region]
    return (
        usage(
            "analyticsGB",
            "GB",
            "Pay-as-you-go Analytics Logs before grants. Exclude any GB on simplified Sentinel pricing.",
            "10",
            Meter(logs, "1 GB"),
            prior=True,
        ),
        capacity(
            "retainedGBMonths",
            "GB-months",
            "Average paid interactive retention beyond the included period.",
            "0",
            Meter(retention, "1 GB/Month"),
        ),
    )


def node(region=EAST2, hours="730"):
    meter = {
        EAST: "3da19ca3-6007-4a29-89ea-cab10c2010ed",
        EAST2: "aa182a10-b13d-41c5-8028-2cb317e7d050",
    }[region]
    return capacity(
        "nodeHours",
        "node-hours",
        "Whole Linux D4s v3 worker hours across the affected clusters. Exclude nodes already paid for when incremental.",
        hours,
        Meter(meter, "1 Hour"),
    )


def blobs():
    return (
        usage(
            "hotGBMonths",
            "GB-months",
            "Average GPv2 Hot LRS block blob storage including retained versions.",
            "10",
            Meter("10b97fb2-5db4-4ad2-a4e0-69b858d6b52d", "1 GB/Month"),
            prior=True,
        ),
        usage(
            "blobWrites",
            "operations",
            "Count billed Hot LRS write requests including block commits and retries.",
            "10000",
            Meter("3d7aa86c-0e9d-4139-b59f-cc5bad92b873", "10K", "0.0001"),
            whole=True,
        ),
        usage(
            "blobReads",
            "operations",
            "Count billed Hot read requests including ranges and verification reads.",
            "10000",
            Meter("c12cb4fa-c6cf-4972-98c0-eb65115d669d", "10K", "0.0001", "DZH318Z0BPH7/0067"),
            whole=True,
        ),
    )


HUBS = (
    capacity(
        "throughputUnitHours",
        "TU-hours",
        "Standard namespace throughput units times hours. Count each unit once across partitions.",
        "730",
        Meter("62d94a65-9300-48a6-8c15-0e70fc41eb44", "1 Hour"),
    ),
    usage(
        "ingressEvents",
        "billable events",
        "Sum ingress in 64 KB billing increments per event. Include re-sends, exclude consumer reads.",
        "25920000",
        Meter("d0a685ee-f093-4c5c-ba76-3ec342a75de7", "1M", "0.000001"),
        whole=True,
    ),
)
ARC = "hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/"
CLUSTER = external(
    "clusterExtras",
    "monthly allocation",
    "Unpriced system nodes, cluster management, disks and networking excluding the modeled workers.",
)
NETWORK = external(
    "transfer",
    "monthly allocation",
    "Network, routing, transfer and endpoints outside the listed services.",
)
PROFILES = {
    "cdc": Profile(
        "data/event-hubs-kafka/mainframe-cdc",
        EAST2,
        "Standard Event Hubs. Standalone mirrors the parent with Capture. Price namespace capacity once and ingress per workload.",
        (
            *HUBS,
            capacity(
                "captureUnitHours",
                "TU-hours",
                "Units charged for Capture during enabled hours. Enter zero if disabled or already covered.",
                "730",
                Meter("36085934-4216-4d15-a257-9670b5eb12dc", "1 Hour"),
            ),
            external(
                "replication",
                "monthly allocation",
                "Db2 replication software, initial load, receivers, Capture storage and retention overage.",
            ),
            NETWORK,
        ),
    ),
    "tic-export": Profile(
        "security/zero-trust-network-firewall/tic-export",
        EAST2,
        "Pilot region. Premium firewall and dedicated Standard namespace with Capture disabled.",
        (
            *HUBS,
            capacity(
                "firewallHours",
                "firewall-hours",
                "Premium firewall deployment hours excluding data processing.",
                "730",
                Meter("15bf80cd-28af-5664-9afd-fbf210165a80", "1 Hour"),
            ),
            external(
                "export",
                "monthly allocation",
                "Firewall processing, diagnostic export, collector, retention, routing and networking.",
            ),
        ),
    ),
    "ibm-mq": Profile(
        "integration/logic-apps-standard/ibm-mq",
        EAST2,
        "WS1 host with 1 vCPU and 3.5 GiB per worker. GPv2 Hot LRS for receipts and a GPv2 queue.",
        (
            capacity(
                "workerHours",
                "worker-hours",
                "Sum allocated WS1 worker hours across instances, including idle time.",
                "730",
                Meter("55642d46-bc15-57ce-b805-3ced4fc91dae", "1 Hour"),
                Meter("da514b4f-795e-5984-aa45-c50d036c19d1", "1 GiB Hour", "3.5"),
            ),
            *blobs(),
            usage(
                "queueWrites",
                "operations",
                "Queues v2 LRS Class 1 requests, including PutMessage retries.",
                "10000",
                Meter("3d9656a5-22b8-424c-95f1-bff7afa0814e", "10K", "0.0001"),
                whole=True,
            ),
            external(
                "mqExtras",
                "monthly allocation",
                "MQ licensing and connectivity, workflow storage, other operations, connectors and logs.",
            ),
        ),
    ),
    "ims": Profile(
        "database/sql-managed-instance/ims-rehost",
        EAST2,
        "General Purpose Gen5 with SQL license included. Do not use for Azure Hybrid Benefit.",
        (
            capacity(
                "vcoreHours",
                "vCore-hours",
                "Provisioned GP Gen5 vCores times hours. Four cores for 730 hours gives 2920.",
                "2920",
                Meter("bbda07af-6ec3-45ad-8b31-349063b2fe1d", "1 Hour"),
                Meter("e52d6d04-c8a8-4387-9e76-0ceab532a294", "1 Hour", region="Global"),
            ),
            external(
                "imsExtras",
                "monthly allocation",
                "Raincode, batch workers, additional storage, IOPS, backups and network.",
            ),
        ),
    ),
    "zos": Profile(
        "database/sql-database-security-module/zos-oltp",
        EAST,
        "SQL S0 database and Linux AKS workers. Pod requests alone do not establish a need for extra nodes.",
        (
            capacity(
                "s0Hours",
                "database-hours",
                "Hours per provisioned S0 database, summed across databases. Converted to billed days.",
                "730",
                Meter("a149966f-73b4-4e1d-b335-d2a572b1e6bd", "1/Day", "1/24"),
            ),
            node(EAST),
            CLUSTER,
            external(
                "gateway",
                "monthly allocation",
                "Terminal gateway, private endpoints, backup and runtime licensing.",
            ),
        ),
    ),
    "sap": Profile(
        "industry/sap-on-azure/suse-automation",
        EAST2,
        "One HANA, one ASCS and one PAS for the non-HA rehearsal, using parent development sizes. Rehearsal hours must be additional.",
        (
            capacity(
                "rehearsalHours",
                "simultaneous hours",
                "Hours for the entire E16s v5 + D4s v5 + D8s v5 Linux set. Exclude overlapping uptime.",
                "4",
                Meter("e1dcbbab-002e-5492-aa6a-4c9aa5af7c54", "1 Hour"),
                Meter("ee39e5c1-268f-547c-b3b2-f318b5552e79", "1 Hour"),
                Meter("0ed3f192-c7a4-5afd-8ded-60c7e1a7c83a", "1 Hour"),
            ),
            external(
                "licenses",
                "monthly allocation",
                "SUSE image subscription, SAP entitlements and support after existing coverage.",
            ),
            external(
                "media",
                "monthly allocation",
                "Installation media, Azure Files reads, allocated disks and networking.",
            ),
        ),
    ),
    "skytap": Profile(
        "hybrid/azure-migrate/skytap-power",
        EAST2,
        "Azure migration staging with Hot LRS block blobs. Use separate requests for chunks and retries.",
        (
            *blobs(),
            NETWORK,
            external(
                "power",
                "monthly allocation",
                "Power compute, storage and AIX or IBM i licensing. Keep one-time migration fees separate.",
            ),
        ),
    ),
    "aks-release": Profile(
        "devops/cicd-pipeline-azure-devops/examples/aks-release",
        EAST2,
        "Illustrative East US 2 staging and production workers with Standard registries. Confirm actual cluster and registry regions.",
        (
            node(hours="1460"),
            capacity(
                "registryHours",
                "registry-hours",
                "Total Standard ACR hours across distinct registries, excluding existing capacity in incremental mode.",
                "1460",
                Meter("984c39d8-2499-4233-8a97-fb002a809f8f", "1/Day", "1/24"),
            ),
            CLUSTER,
            external(
                "release",
                "monthly allocation",
                "Agent time and licenses, registry overage and cross-region releases including retries.",
            ),
        ),
    ),
    "network-security": Profile(
        "networking/network-security-module",
        EAST,
        "NSG diagnostics routed to an East US workspace. Use zero GB when disabled.",
        (
            *monitoring(EAST),
            external(
                "networkSecurity",
                "monthly allocation",
                "DDoS coverage, network charges, flow logs and other destinations.",
            ),
        ),
    ),
    "avd-local": Profile(
        "compute/azure-virtual-desktop/azure-local",
        EAST2,
        "Azure Local session-host service fee. Excludes cloud VM rental. Medium assumes four active vCPUs for 160 hours.",
        (
            usage(
                "activeVcpuHours",
                "vCPU-hours",
                "Sum active vCPUs times running hours across session hosts, independent of session counts.",
                "640",
                Meter("d9b6d691-8197-58e4-b709-6c9978d2f289", "1/Hour"),
            ),
            *monitoring(),
            external(
                "users",
                "uncovered user-months",
                "Eligible AVD user license shortfall after existing assignments.",
            ),
            external(
                "local",
                "monthly allocation",
                "Azure Local service fee, physical hosts and local SMB profile storage.",
            ),
        ),
    ),
    "xdr": Profile(
        "security/microsoft-defender-for-cloud/xdr",
        EAST2,
        "Simplified pay-as-you-go Sentinel pricing only. Do not also bill the same ingestion through Log Analytics.",
        (
            usage(
                "sentinelGB",
                "GB",
                "Chargeable analyzed GB after free tables, exclusions and applicable benefits.",
                "10",
                Meter("6b2a7d06-926f-5c7c-a2f0-c486db228a28", "1 GB"),
            ),
            external(
                "defender",
                "monthly allocation",
                "Uncovered product licenses after bundle entitlements.",
            ),
            external(
                "operations",
                "monthly allocation",
                "Additional table retention, automation, exports and collectors.",
            ),
        ),
    ),
    "exchange": Profile(
        "security/pim-conditional-access/exchange-pilot",
        EAST2,
        "Price distinct uncovered users by product. Sign-in diagnostics are optional, enter zero if not routed.",
        (
            *monitoring(),
            external(
                "exchange",
                "uncovered user-months",
                "Distinct Exchange Online shortfall after exclusions and suite coverage.",
            ),
            external(
                "entra",
                "uncovered user-months",
                "Conditional Access entitlement shortfall without duplicating bundle costs.",
            ),
            external(
                "other",
                "monthly allocation",
                "Other Intune or mailbox charges, excluding bundled rights.",
            ),
        ),
    ),
    "vending": Profile(
        "governance/enterprise-scale-landing-zone/examples/subscription-vending",
        EAST2,
        "Subscription provisioning. The sample assumes central logging. Budget thresholds never represent spend.",
        (
            *monitoring(),
            external(
                "workloads",
                "monthly allocation",
                "Priced child resource inventory excluding the monitoring and shared charges here.",
            ),
            external(
                "shared",
                "monthly allocation",
                "Allocated connectivity, security and governance services once per subscription.",
            ),
        ),
    ),
    "benchmark": Profile(
        "security/defender-for-cloud/workload-benchmark",
        EAST2,
        "Azure portal Defender for Servers P2 and Storage Standard after trials. Inapplicable to Defender portal workload-unit subscriptions.",
        (
            usage(
                "serverHours",
                "paid node-hours",
                "Only Linux VM hours without existing P2 coverage, trials or benefits.",
                "730",
                Meter("0fad698c-40bf-4ee1-a096-565fc6f0cddd", "1/Hour"),
            ),
            usage(
                "accountHours",
                "paid account-hours",
                "Only newly covered storage hours for incremental estimates.",
                "730",
                Meter("d168b937-9289-505b-bb69-9da28fab6264", "1/Hour"),
            ),
            usage(
                "excessTransactions",
                "billable transactions",
                "Count only transactions above the included volume, per account.",
                "0",
                Meter("4fc4d5e7-cd22-5a21-a26e-3051d2edd621", "1M", "0.000001"),
                whole=True,
            ),
            usage(
                "scannedGB",
                "GB",
                "Malware data scanned after exclusions. Enter zero when disabled.",
                "10",
                Meter("794dfe11-3939-59f8-aa78-25f9b19ed7ed", "1 GB"),
            ),
            external(
                "remediation",
                "monthly allocation",
                "Remediation, backup and underlying assets attributable to this workload.",
            ),
        ),
    ),
    "connected": Profile(
        ARC + "connected",
        EAST2,
        "Conditional Azure Managed Redis Balanced B3 comparison. Confirm the supplied journal endpoint supports this choice.",
        (
            capacity(
                "cacheNodeHours",
                "node-hours",
                "Sum B3 hours across nodes. HA example uses two nodes, one cache.",
                "1460",
                Meter("40ddea3f-177d-5aea-87ab-aee0a6df5b82", "1 Hour"),
            ),
            external(
                "runtime",
                "monthly allocation",
                "Existing cluster allocation, Arc extensions and relay traffic.",
            ),
        ),
    ),
    "edge": Profile(
        ARC + "edge",
        "local",
        "The recipe uses an existing in-cluster journal. Obtain local costs or allocations from the site owner.",
        (
            external(
                "storage",
                "GB-months",
                "Retained journal, unacknowledged events, indexes and persistence overhead at the site.",
            ),
            external(
                "compute",
                "node-hours",
                "Attributable edge cluster capacity. Exclude existing headroom in incremental mode.",
            ),
            external(
                "relay",
                "monthly allocation",
                "Arc extensions and reconnect traffic by actual route.",
            ),
        ),
    ),
}
