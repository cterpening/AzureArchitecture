"""Sizing guidance for architecture roots without a mapped estimate row."""

GUIDANCE = {
    "ai-ml/azure-ai-foundry-agent-baseline/agent-pool": (
        "Count monthly requests, Search queries and specialist calls. Add selector tokens for "
        "ambiguous requests, Cosmos DB history writes and retention, and any extra AKS capacity."
    ),
    "ai-ml/azure-ai-foundry-agent-baseline/stock-requests": (
        "Measure tokens for both intake and purchasing, then count Cosmos DB reads and writes "
        "through approval. Estimate active and idle time for one to three Container Apps replicas "
        "at 0.5 vCPU and 1 GiB each."
    ),
    "ai-ml/basic-foundry-chat/landing-zone": (
        "The East US test plan supplies the region for two private endpoints. If the Foundry "
        "endpoint is reused, remove both account rows and retain the sites endpoint. Measure "
        "traffic by direction and add any extra App Service workers, agent tokens and logs."
    ),
    "compute/aks-baseline/examples/gitops": (
        "Compare resource requests for Flux and both staging and production overlays with spare "
        "AKS capacity. Add any extra node hours, registry transfers and log ingestion."
    ),
    "compute/azure-container-apps-jobs/atlas-private-link": (
        "The East US 2 test fixture includes one Azure private endpoint. Replace the traffic "
        "example with the mirror job's measured GB per direction. Request a regional Atlas quote "
        "for the three M10 members, storage and point-in-time recovery."
    ),
    "compute/azure-container-apps-jobs/raincode-compiler": (
        "Multiply monthly compiler runs by measured seconds at 1 vCPU and 2 GiB per replica. "
        "Use the Container Apps environment plan and confirm Raincode licensing separately."
    ),
    "compute/azure-virtual-desktop/azure-local": (
        "Count named users and peak concurrent RemoteApp sessions. Allocate the Azure Local "
        "Windows host, user entitlements, FSLogix share capacity and broker log ingestion."
    ),
    "compute/azure-virtual-desktop/bcdr": (
        "Size active and warm standby session hosts in both regions. Verify the two 100 GiB Premium "
        "Files shares and endpoint counts. Measure cross-region FSLogix writes and recovery test hours."
    ),
    "data/event-hubs-kafka/mainframe-cdc": (
        "Measure the initial Db2 load separately from ongoing change events and replay traffic. "
        "Check spare namespace throughput and seven-day retention, then add replication tool "
        "licensing and receiver compute."
    ),
    "database/sql-database-security-module/zos-oltp": (
        "Replay a representative peak of terminal transfers to measure AKS CPU and memory, "
        "SQL compute and transaction log growth. Check remaining capacity on the existing "
        "cluster and database before adding resources."
    ),
    "database/sql-managed-instance/hsm-tde": (
        "For a full release, price one zone-redundant Business Critical Gen5 instance in each "
        "region with 8 vCores and 256 GB of storage each. Include the multi-region Managed HSM "
        "pool, backups and replication. Verify both endpoint charges against the release plan."
    ),
    "database/sql-managed-instance/ims-rehost": (
        "Measure IMS data volume, log growth and peak CPU during a representative "
        "batch. Check available SQL Managed Instance capacity, backup retention and Raincode "
        "runtime licensing."
    ),
    "devops/cicd-pipeline-azure-devops/examples/aks-release": (
        "Count build and deployment minutes per release, retained registry GB and image transfers "
        "between staging and production. Check both AKS targets for temporary rollout capacity."
    ),
    "governance/enterprise-scale-landing-zone/examples/subscription-vending": (
        "Inventory application resources by region and SKU and allocate shared networking, "
        "monitoring and security charges per subscription. Compare that estimate with the "
        "configured budget and its 80% alert threshold."
    ),
    "hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/connected": (
        "Identify the platform Redis service behind the supplied host and port. Size the dispatch "
        "journal by peak requests, retained data and relay traffic, then check available cluster "
        "and cache capacity."
    ),
    "hybrid/arc-enabled-kubernetes/adaptive-apps/recipes/edge": (
        "Use the longest expected disconnection and event rate to size the local journal and "
        "outbox. Allocate edge cluster storage and compute, then measure relay traffic when "
        "connectivity returns."
    ),
    "hybrid/azure-migrate/skytap-power": (
        "Measure backup GB, Blob staging days, restore reads and transfer to the target region. "
        "Obtain a separate quote for Power compute, storage and AIX or IBM i entitlements."
    ),
    "industry/sap-on-azure/internet-connectivity": (
        "Select the hub region and measure WAF v2 capacity as the gateway scales from "
        "two to eight instances. Check the public IP allocation, then add firewall traffic, hub peering and logs."
    ),
    "industry/sap-on-azure/internet-connectivity/workload-side": (
        "Provide the site region and Linux VM size for two Web Dispatchers, SAProuter and Cloud "
        "Connector. Include four Premium OS disks and diagnostics. Replace the peering traffic example."
    ),
    "industry/sap-on-azure/landscape": (
        "Identify recovery sites within the six SAP environments. Size compute for each "
        "and add hub transit, peering traffic and replicated changes. Verify how many 4 TiB Premium "
        "NetApp pools are needed beyond the priced allocation."
    ),
    "industry/sap-on-azure/netweaver-windows": (
        "Choose Windows VM sizes for the central services, application and SQL pairs across two "
        "zones. Add SQL Server licensing and six OS disks. The two Standard internal load "
        "balancers include the central services and SQL listener rules. Add processed GB and "
        "check the four priced data and log disks against the database layout."
    ),
    "industry/sap-on-azure/oracle-production": (
        "Confirm VM sizes for each of the five roles in both zones and four Premium data, "
        "redo and recovery disks per database host. Add Oracle licensing and Data Guard traffic."
    ),
    "industry/sap-on-azure/suse-automation": (
        "Start with the SAP deployment's SLES host sizes, uptime and subscription terms. Add "
        "the Azure Files installation media capacity, read operations and extra VM time for "
        "automation rehearsals."
    ),
    "integration/logic-apps-standard/ibm-mq": (
        "Measure polling frequency, messages, retries and receipt size. Check the existing Logic "
        "Apps Standard plan and add Blob writes, verification reads, retention, queue operations "
        "and IBM MQ connectivity."
    ),
    "networking/azure-route-server/routed-appliances": (
        "Verify the test region and size for both Linux appliances. Check whether existing IPs "
        "replace the two new addresses. Add Premium OS disks, tunnel egress and diagnostics, "
        "and allocate the shared Route Server cost once."
    ),
    "networking/expressroute-vpn-coexist/private-peering": (
        "The 200 Mbps Standard metered test circuit costs $145 per full month in each "
        "commercial zone. Confirm bandwidth and peering site. Price outbound GB in the actual "
        "zone, then add provider fees and the applicable share of the ExpressRoute gateway."
    ),
    "networking/network-security-module": (
        "Identify which of the four subnets send diagnostics or existing flow logs. Estimate "
        "log GB and retention by destination, then check any shared DDoS protection plan "
        "and billable network paths."
    ),
    "networking/virtual-wan/massive-scale": (
        "The topology includes four hubs, eight inspection VMs, four NAT gateways, four "
        "ExpressRoute gateways, eight connections and four load balancers. Confirm the "
        "test inputs, then add provider circuits, disks, processed data and transfer by "
        "path."
    ),
    "networking/virtual-wan/massive-scale/workload-spokes": (
        "Confirm both regions and the default layout of two spokes per hub across four hubs. "
        "Measure traffic per spoke and diagnostic GB, then reconcile shared hub charges with "
        "the connectivity deployment."
    ),
    "networking/vpn-gateway/domain-replicas": (
        "Confirm two Standard_D2s_v5 Windows Server hosts and one 64 GiB directory disk each. "
        "Add Premium OS disks, replication traffic over the existing private connection and "
        "VM monitoring."
    ),
    "reliability/availability-zones/vm-workload": (
        "Compare the linked profile with observed VM hours for both scale sets. Verify the WAF "
        "gateway and one Premium ZRS journal disk per API instance. Add internal load balancer "
        "hours and processed GB. Replace the illustrative log quantity with measured GB."
    ),
    "security/azure-sentinel-siem/incident-response": (
        "Estimate monthly incidents and retries, then count Consumption Logic App actions and "
        "Automation job minutes per incident. Add storage operations, evidence retention and "
        "incremental Sentinel ingestion."
    ),
    "security/defender-for-cloud/workload-benchmark": (
        "Inventory the target Linux VMs and storage accounts covered by the seven checks. "
        "Confirm enabled Defender plans, protected resource counts and billable scans in the "
        "parent subscription."
    ),
    "security/microsoft-defender-for-cloud/xdr": (
        "Identify existing Defender XDR entitlements and connected sources. Measure daily "
        "billable GB by Sentinel table after exclusions and add retention and collector runtime."
    ),
    "security/pim-conditional-access/exchange-pilot": (
        "Count distinct pilot users across the four access policies. Compare required Entra and "
        "Exchange entitlements with assigned licenses and include any additional sign-in log "
        "retention."
    ),
    "security/zero-trust-network-firewall/tic-export": (
        "Measure firewall network-rule log events and bytes per day. Check namespace throughput "
        "for the two-partition event hub and include two-day retention, export and receiver costs."
    ),
    "storage/azure-netapp-files/teamcenter/baseline": (
        "Measure resource log GB from the web, enterprise and database security groups. "
        "Size Teamcenter hosts, database and NetApp file storage separately from this network "
        "baseline."
    ),
    "storage/netapp-cross-region/enterprise-share": (
        "Check spare Premium pool capacity in both regions against the default 100 GiB volume "
        "quota per site. Estimate initial replication and changed GB at the selected interval, "
        "then add any required pool expansion."
    ),
}
