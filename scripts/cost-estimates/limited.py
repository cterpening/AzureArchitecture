"""Sizing guidance for starters whose first estimate covers only logs or secrets."""

GUIDANCE = {
    "ai-ml/azure-bot-service": (
        "F0 registers the bot with a placeholder messaging endpoint. Group monthly messages by "
        "standard and premium channel in bot analytics. Size the actual endpoint host in "
        "instance-hours and add any AI calls separately."
    ),
    "ai-ml/azure-form-recognizer": (
        "Use the FormRecognizer S0 account logs to group billable pages by model and feature. "
        "Multiply monthly documents by pages analyzed per document and add any custom model "
        "training hours separately."
    ),
    "ai-ml/cognitive-services": (
        "The S0 multi-service account leaves the API mix open. Export monthly calls by operation "
        "and split them into the applicable units, such as images, text records or audio hours, "
        "before applying each API's tiers."
    ),
    "compute/aks-fleet-manager": (
        "The fleet requests a hub profile. Resolve the member map from the Terraform plan, list "
        "hub and member clusters by region, then allocate each cluster's management hours, node "
        "VM hours and disks once across consumers."
    ),
    "compute/azure-container-apps-jobs": (
        "Each manual job replica requests 0.5 vCPU and 1 GiB. Sum actual replica seconds across "
        "runs and retries, then multiply by each request for vCPU-seconds and GiB-seconds. The "
        "600-second timeout is an upper bound per attempt."
    ),
    "compute/azure-hpc-cache": (
        "The template requests a 3,072 GB Standard_2G HPC Cache. Establish a deployable "
        "replacement from measured peak throughput and working set, then price its provisioned "
        "hours, backing storage GB-months and data transfers."
    ),
    "compute/azure-kubernetes-fleet": (
        "The fleet declaration leaves hub and member sizing open. Inventory connected AKS "
        "clusters, their node pools and uptime. Keep existing cluster costs in a shared budget "
        "and add only incremental hub or workload hours here."
    ),
    "compute/azure-red-hat-openshift": (
        "Start with three D4s_v3 workers and a 128 GB disk per worker. Get the D8s_v3 control "
        "plane count from the OpenShift plan, calculate VM hours per role, then add applicable "
        "OpenShift fees, disks and ingress."
    ),
    "compute/azure-spring-apps": (
        "The B0 Spring service declares an app without a running deployment profile. Obtain "
        "replica counts and CPU and memory requests from the intended release. Compare those "
        "resource-hours with the plan's included capacity or size a supported migration target."
    ),
    "compute/azure-spring-apps-v2": (
        "The S0 Java deployment requests two replicas at 0.5 vCPU and 1 GiB each. Multiply by "
        "running hours, apply included service capacity once, then add excess compute, memory and "
        "traffic or size those replicas on the migration target."
    ),
    "compute/service-fabric-managed": (
        "The Basic cluster requests three D2s_v3 Windows Server 2022 nodes. Multiply three by "
        "monthly uptime for VM hours, add one 128 GB data disk per node plus OS disks, and size "
        "load balancer rules and processed GB."
    ),
    "data/azure-data-explorer": (
        "Start with one Dev D11_v2 Data Explorer node and monthly running hours. Use daily "
        "compressed ingestion to size 30 days of retained data and seven days of hot cache. Apply "
        "the matching development SKU and any applicable service fees."
    ),
    "data/azure-data-factory": (
        "A factory alone supplies no pipeline schedule. From activity run history, count monthly "
        "orchestrations and sum copy duration multiplied by data integration units per run. "
        "Separate managed runtime, self-hosted execution and any data flow compute."
    ),
    "data/azure-hdinsight": (
        "Expand the Hadoop cluster plan into E4a_v4 head nodes, two E4a_v4 workers and A2_v2 "
        "ZooKeeper nodes. Multiply each role count by uptime and add HDInsight fees and disks. "
        "Replace the lake storage example with measured GB-months."
    ),
    "data/azure-purview": (
        "Use the Purview account's governance and scan reports to count governed assets and scan "
        "runs per source. Match the selected billing model to those assets and any metered "
        "processing hours, keeping shared catalog charges in one budget."
    ),
    "data/azure-synapse-analytics": (
        "The Synapse workspace uses an LRS hierarchical lake. Sum serverless SQL bytes processed "
        "per query into monthly TB and measure average lake GB and read and write operations. Add "
        "dedicated pool hours only if provisioned."
    ),
    "data/cosmos-db-multi-region": (
        "The account targets East US and West US with multiple writes. Resolve the items and "
        "sessions throughput assignments from the plan. Count shared database RU/s once or sum "
        "dedicated container RU/s, then size replicated throughput and storage by region."
    ),
    "data/data-lake-with-azure-data-lake-storage": (
        "Use capacity reports for raw, curated, consumption and archive containers in the Hot LRS "
        "lake. Include seven days of retained deletions and count hierarchical namespace "
        "operations. A container named archive does not establish the blob access tier."
    ),
    "data/etl-data-factory-synapse": (
        "Count Data Factory activity runs and copy DIU-hours. For the Small Spark pool sum active "
        "nodes, between three and five, multiplied by run hours including the 15-minute pause "
        "delay. Replace the lake example with raw and curated GB and add file operations."
    ),
    "data/microsoft-fabric-analytics": (
        "The starter creates raw and curated lake filesystems. Size average GB and file "
        "operations by zone. If Fabric capacity is enabled, take the F SKU and active hours from "
        "its schedule and allocate shared capacity once across workspaces."
    ),
    "data/synapse-analytics-end-to-end": (
        "Use Spark history for the three to ten Small nodes and include the 15-minute auto-pause "
        "delay in node-hours. Add serverless SQL TB scanned and lake GB-months. Include a "
        "dedicated SQL pool or Event Hubs only when enabled."
    ),
    "data/synapse-link-cosmos": (
        "Analytical storage is enabled with unlimited retention on the Cosmos container. Record "
        "monthly growth in analytical GB and read and write operations separately from "
        "transactional RU/s and GB. Add Synapse query TB and replace the lake storage example "
        "with measured GB."
    ),
    "database/azure-cosmosdb-cassandra": (
        "The Cassandra keyspace shares 400 RU/s across its tables. Model four 100 RU/s blocks per "
        "running hour in each of East US 2 and West US 2 under single-write pricing. Add regional "
        "storage and replication traffic."
    ),
    "database/azure-sql-managed-instance-auto": (
        "The General Purpose Gen5 instance requests four vCores and 32 GB with BasePrice. "
        "Document eligible license coverage before using the benefit. Multiply vCores by running "
        "hours and include applicable storage, excess backups and any license shortfall."
    ),
    "database/cosmos-db-postgresql": (
        "Use one coordinator and two workers, each at two vCores and 131,072 MB of storage. "
        "Obtain separate coordinator and worker rates for the supported deployment, multiply by "
        "active hours and add storage and backup growth. HA is disabled."
    ),
    "database/cosmos-mongodb": (
        "Read the MongoDB database and collection throughput settings from the deployed account. "
        "Model dedicated or shared RU/s once per hour or use measured consumption for serverless. "
        "Include average data and index GB from account metrics."
    ),
    "database/mariadb": (
        "Use the legacy B_Gen5_1 profile, 5,120 MB initial storage and seven-day backup policy as "
        "migration inputs. Select a supported target from measured CPU, memory and IOPS, then "
        "size compute hours, growing storage and backup GB-months."
    ),
    "devops/azure-dashboard": (
        "The portal dashboard defines a view. Inventory its tile data sources and multiply active "
        "sessions by refreshes per session to estimate queries. Allocate any metered data scans "
        "or external monitoring services to the owning workspace once."
    ),
    "devops/azure-dev-box": (
        "Dev Center and its project leave the Dev Box pool unspecified. Choose a box size, "
        "multiply active developers by boxes per developer and powered hours, then add retained "
        "disk GB-months. Compare with any applicable monthly cap."
    ),
    "devops/azure-monitor-baseline": (
        "The log rule checks a 15-minute request window every five minutes. Count monitored CPU "
        "time series across target VMs, scheduled log rules by frequency and email deliveries "
        "from alert history. Avoid adding the same App Insights logs twice."
    ),
    "devops/azure-monitor-logs": (
        "Container Insights and VM Insights are selected. Use billable table usage by cluster and "
        "machine to replace the ingestion example. Add any extra retention in GB-months and "
        "metered metrics samples after excluding overlapping agent streams."
    ),
    "devops/backup-disaster-recovery": (
        "Use the two vaults to separate backup and disaster recovery. Group protected VMs by size "
        "and project changed GB through 30 daily, 12 weekly and 12 monthly points. Add replicated "
        "machine-months, destination disks and failover test hours."
    ),
    "devops/backup-recovery-vault": (
        "List VMs and file shares actually bound to the policies. Use daily change rates and the "
        "VM and share retention schedules to estimate retained GB. Separate VM vault storage, "
        "file snapshots and applicable cross-region restore storage."
    ),
    "devops/chaos-studio": (
        "The experiment template contains a one-minute delay. Inspect the final experiment "
        "definition for real faults, then sum fault minutes by execution and target. Budget the "
        "test resources and recovery capacity separately from the delay."
    ),
    "devops/deployment-environments": (
        "The Dev Center project limits boxes per user but provides no environment schedule. "
        "Export the selected environment template, multiply resource hours by concurrent "
        "environments and lifetime, and include persistent disks between deployments."
    ),
    "devops/devtest-labs": (
        "The five-VM policy is a ceiling per user. Use lab inventory to group machines by size "
        "and multiply by their scheduled powered hours. Keep retained disks, images and any "
        "shared networking in the budget after shutdown."
    ),
    "devops/image-builder": (
        "Use Image Builder run logs for temporary build VM size and minutes per Ubuntu build. "
        "Count successful and retried runs. Size gallery storage from image GB, versions kept and "
        "replicas per region, then add replication traffic."
    ),
    "devops/lab-services": (
        "The lab specifies five Classic Fsv2 Windows seats. Use class schedules and session logs "
        "to sum running seat-hours including idle time before shutdown. Apply the matching lab "
        "units or size an equivalent supported classroom environment."
    ),
    "devops/monitor-alerts-action-groups": (
        "Count CPU time series and the five-minute error log rule separately. Use alert history "
        "for resource deletions and rule firings to estimate email deliveries per month, then "
        "apply the action group's available notification allowances once."
    ),
    "devops/monitor-workbooks": (
        "The workbook stores a report definition. Inspect its queries and refresh interval, "
        "estimate monthly executions from user sessions, then measure any billable data scanned "
        "per execution. Share the underlying workspace ingestion across reports."
    ),
    "devops/service-health-alerts": (
        "The three Service Health rules cover incidents, maintenance and advisories. Count "
        "matching events by month and multiply by recipients per action group. Apply notification "
        "allowances by channel and add any downstream automation runs."
    ),
    "devops/site-recovery": (
        "The replication policy retains 24 hours of recovery points with hourly application "
        "snapshots. Inventory protected machines and changed GB per day. Size replica disks, "
        "cache, cross-region transfer and test failover VM hours from that inventory."
    ),
    "disaster-recovery/backup-policy-vms": (
        "Resolve the VM IDs actually attached to the policy. Group by protected size, then use "
        "daily changed GB and seven daily, four weekly and twelve monthly points to estimate "
        "retained storage with the selected restore redundancy."
    ),
    "disaster-recovery/backup-vault": (
        "The blob policy sets 30 days of operational retention. List protected storage accounts "
        "and measure change feed, retained versions and deleted GB. Add vaulted storage only for "
        "configured vaulted backups, keeping source storage separate."
    ),
    "disaster-recovery/backup-vms": (
        "Use the vault's protected item list to count machines by size. Estimate stored GB from "
        "each initial copy and subsequent changes under 30 daily, 12 weekly and 12 monthly "
        "points. Count coincident recovery points only once."
    ),
    "disaster-recovery/site-recovery": (
        "Two vault declarations do not establish replication volume. List enabled machines and "
        "protection start dates by region, then add eligible protected machine-months, replica "
        "disk GB, changed GB transferred and hours spent testing recovery."
    ),
    "disaster-recovery/site-recovery-avs": (
        "Identify the AVS guests covered by the fabric mapping. Use the target replication path, "
        "24-hour recovery window and hourly snapshots to size changed GB, replica disks and "
        "protected machine-months. Budget standby AVS hosts separately if required."
    ),
    "governance/azure-advisor": (
        "The Advisor rule routes recommendations to email. Count matching recommendations and "
        "recipients from action history for monthly deliveries. Track any remediation resources "
        "and realized savings separately from the alert configuration."
    ),
    "governance/azure-blueprints": (
        "The embedded deployment returns Blueprint metadata with an empty resource list. Export "
        "the actual policy and deployment artifacts for each target subscription and cost the "
        "resulting resource counts, SKUs and running hours separately."
    ),
    "governance/azure-lighthouse": (
        "The Lighthouse assignment delegates reader and contributor access. Inventory customer "
        "subscriptions and allocate shared management tooling by tenant or managed resource "
        "count. Keep any managed service contract and customer workload charges separate."
    ),
    "governance/azure-policy-initiatives": (
        "The initiative groups a mandatory tag policy. List actual assignment scopes and affected "
        "resources from compliance reports. Include any remediation job runs and exported "
        "evaluation data in GB only where those workflows are enabled."
    ),
    "governance/azure-sandbox": (
        "The shared network reserves a Bastion subnet. Use the enabled Terraform resources to "
        "count Bastion and NAT gateway hours, public IP hours and any application VM disks. Add "
        "peering GB only when the optional network is connected."
    ),
    "governance/azure-tags-governance": (
        "The definition describes resource group tag inheritance. Identify where it is assigned "
        "and count resources requiring remediation from compliance results. Size optional "
        "automation runs and exported logs separately from the tagged workloads."
    ),
    "governance/cost-management": (
        "The monthly budget of 1,000 sets 80 percent forecast and 100 percent actual alerts. Use "
        "resource group cost exports for actual spend and count resulting notifications. Keep the "
        "threshold out of the resource subtotal."
    ),
    "governance/management-groups": (
        "Platform, workloads, sandbox and decommissioned are management groups. Export their "
        "child subscriptions, deduplicate subscription IDs and assign shared monitoring or policy "
        "rollout costs once. Use each subscription's resource usage for workload estimates."
    ),
    "governance/policy-exemptions": (
        "The encryption audit has a dated development waiver. Inventory exempt disks and their GB "
        "by tier at expiry. Price any planned key operations, key infrastructure and remediation "
        "jobs separately from the exemption record."
    ),
    "governance/resource-graph": (
        "The deployment saves Resource Graph queries. Determine execution frequency and exported "
        "rows per run from the inventory workflow, then size any scheduled automation minutes and "
        "retained export GB. Keep inventoried resource costs with each owner."
    ),
    "governance/sovereign-landing-zone": (
        "The subscription policy restricts allowed locations. Export the approved regions and "
        "cloud from the assignment and match each proposed workload SKU and resource-hour "
        "quantity to that cloud's catalog. Allocate shared compliance reporting separately."
    ),
    "governance/waf-governance": (
        "The Well-Architected governance workspace keeps 90 days of logs. Use Advisor diagnostic "
        "volume by table to replace the ingestion example and estimate retained GB beyond "
        "included days. Count action group deliveries only for connected alert rules."
    ),
    "hybrid/arc-data-services": (
        "The template declares an Arc data controller on prepared Kubernetes infrastructure. Use "
        "its controller profile to reserve CPU, memory and persistent storage. Add SQL instance "
        "vCore-hours by edition only for deployed instances and allocate the host cluster "
        "separately."
    ),
    "hybrid/arc-enabled-kubernetes": (
        "The connected cluster enables Flux. Collect node vCores and hours from the existing "
        "Kubernetes inventory and list extensions actually running. Allocate shared host costs "
        "once, then size any paid security features and container telemetry per cluster."
    ),
    "hybrid/arc-kubernetes": (
        "The ARM template returns cluster metadata with an empty resource list. Obtain the actual "
        "connected cluster inventory, count nodes and vCores and identify enabled extensions. "
        "Allocate host costs separately and measure billable GB across both configured workspaces."
    ),
    "hybrid/arc-sql-server": (
        "Inventory SQL Server instances on the targeted Arc machines by edition, core count and "
        "license coverage. Use qualifying core-hours for any pay-as-you-go instances. Add enabled "
        "Defender coverage separately and avoid charging the host twice."
    ),
    "hybrid/azure-stack-hci": (
        "The HCI registration needs physical host inventory. Sum eligible physical cores across "
        "servers, apply existing license benefits and account for monthly cluster coverage. "
        "Separate hardware, storage and networking from optional Kubernetes deployments."
    ),
    "hybrid/azure-stack-hci/aks-baseline": (
        "The Azure Local cluster requests three A4_v2 control plane VMs and three A4_v2 Linux "
        "workers. Allocate their CPU, memory and storage against host capacity. Add incremental "
        "host licensing and extension usage without treating these as public Azure VMs."
    ),
    "hybrid/azure-vmware-solution": (
        "The private cloud starts with three AV36 hosts in its management cluster. Multiply each "
        "host by provisioned hours under the chosen term and region. Include additional hosts, "
        "connectivity, transferred GB and any separate licensing from the deployment quote."
    ),
    "industry/azure-maps": (
        "The Maps account selects G2. Export monthly calls by API from account metrics and "
        "convert tile requests, geocoding, routing and other operations into their respective "
        "billable transactions. Apply shared allowances once per applicable meter."
    ),
    "industry/azure-operator-nexus": (
        "The embedded templates describe a fabric controller and a single rack with placeholder "
        "identifiers. Obtain the approved rack SKU, server count and site design from the "
        "operator. Use the service quote for rack capacity and separate site connectivity."
    ),
    "industry/azure-orbital": (
        "The spacecraft registration defines a 1 MHz downlink. Use the actual ground station "
        "contact schedule to sum billable minutes by station and band. Size downstream "
        "processing, stored GB and transferred GB from contact data volumes."
    ),
    "industry/iot-central": (
        "The IoT Central application selects ST1. Export active device counts and monthly message "
        "volume by device, including commands and telemetry. Apply the plan's message allowances "
        "and any overage rules before adding external data export costs."
    ),
    "integration/azure-communication-services": (
        "The Communication Services resource selects US data residency. Group call records by "
        "destination and participant-minutes, SMS by destination and segments, and chat or email "
        "by messages. Add any rented phone numbers by month."
    ),
    "integration/azure-logic-apps-consumption": (
        "The Consumption workflow needs an execution history. Multiply monthly runs by actual "
        "trigger, action and connector executions, including retries and loop iterations. Group "
        "connectors by billing class and add retained run history in GB."
    ),
    "integration/azure-notification-hubs": (
        "The namespace selects Free. Compare monthly pushes and registered devices across its "
        "hubs with the tier limits. If the workload needs an upgrade, size one paid namespace and "
        "its overage pushes using delivery metrics."
    ),
    "networking/azure-firewall-manager": (
        "The Premium firewall policy enables insights. Count distinct firewalls attached to the "
        "policy and use the applicable management terms for that scope. Price firewall deployment "
        "hours and processed GB with the firewall owners, then add insights ingestion once."
    ),
    "networking/azure-private-dns-resolver": (
        "The resolver declares one inbound endpoint. Match the deployment location to its "
        "billing zone and adjust the full-month assumption to actual usage. The outbound subnet "
        "is reserved space. Add outbound endpoints and forwarding rulesets only if deployed."
    ),
    "networking/azure-virtual-network-manager": (
        "The network manager covers one subscription with connectivity and security "
        "administration. Export actual managed subscription and virtual network scopes, track "
        "active hours by feature, then add peering traffic and any separately enabled management "
        "features."
    ),
    "networking/dns-private-resolver": (
        "Match the billing zone and active months for one inbound endpoint, one outbound endpoint "
        "and one DNS forwarding ruleset. The on-premises forwarding rule belongs to that ruleset. "
        "Include private zone counts and queries only where optional zones are enabled."
    ),
    "networking/ipv6-dual-stack": (
        "Use same-region hub and spoke traffic measurements for both IPv4 and IPv6. Sum monthly "
        "GB by direction and map ingress and egress at each peering end once. Add two B2s Debian "
        "probe VMs and disks only for enabled lab hours."
    ),
    "networking/load-balancer-internal": (
        "The internal Standard load balancer has one TCP rule on port 80. Apply the initial rule "
        "band for its configured hours and add monthly processed GB from metrics. Size backend "
        "machines separately from the probe and pool."
    ),
    "networking/private-link-service": (
        "The provider exposes a Standard load balancer frontend through Private Link Service. "
        "Obtain configured rule hours and processed GB from the load balancer. Allocate private "
        "endpoint hours and traffic to the consuming subscriptions where those endpoints exist."
    ),
    "networking/virtual-wan": (
        "Start with one Standard Virtual WAN hub and two spoke connections. Use the VPN gateway's "
        "actual scale units, active hours and branch connections. Add routing capacity and "
        "processed GB from hub metrics, plus ExpressRoute only if enabled."
    ),
    "networking/virtual-wan-hub-spoke": (
        "Allocate one Standard hub across the two connected workload networks. Use routing "
        "infrastructure units and provisioned hours, then add GB traversing the hub by path. "
        "Include the optional firewall and public IP only when deployed."
    ),
    "networking/virtual-wan/department-routing": (
        "Use one Standard hub, four workload networks and two inspection networks. Size the two "
        "D2s_v5 appliances by running hours and disk size. Trace monthly GB across peering and "
        "the hub by department and add any enabled NAT or ExpressRoute capacity."
    ),
    "security/azure-attestation": (
        "The attestation provider needs request volume by operation. Export monthly attestations "
        "by workload and establish which operations have applicable meters. Price the "
        "confidential compute hosts by VM size and hours with their owning applications."
    ),
    "security/azure-ddos-ip-protection": (
        "The template attaches a DDoS Network Protection plan to a virtual network. Count the "
        "plan once across covered networks and inventory eligible public IPs for any excess. "
        "Avoid adding separate per-IP protection for addresses already covered."
    ),
    "security/azure-key-vault-advanced": (
        "The Premium vault needs an operation breakdown beyond secret calls. Group monthly "
        "cryptographic operations by key type and size, count active protected keys and "
        "certificate renewals, then add any private connectivity from the deployed network plan."
    ),
    "security/azure-payment-hsm": (
        "The embedded deployment specifies one payShield10K_LMK1_CPS60 payment HSM. Obtain "
        "approved region, device count and term from the service quote. Multiply provisioned "
        "devices by active hours and add a second device only if redundancy is required."
    ),
    "security/defender-for-cloud": (
        "The subscription enables six Defender plans. Export covered VM and SQL counts, container "
        "vCores, storage accounts, vaults and Resource Manager activity. Apply each plan's "
        "billing unit and incremental coverage after removing already protected resources."
    ),
    "security/entra-external-id": (
        "The directory selects B2C Premium P1. Use sign-in reports to count distinct monthly "
        "active users and authentication events requiring separate charges. Establish whether the "
        "deployment uses this existing tenant or needs an External ID migration before selecting "
        "rates."
    ),
    "security/key-vault-managed-hsm": (
        "The Standard vault and optional Standard_B1 Managed HSM have separate billing scopes. "
        "Use vault audit logs to split secret and key operations. If the HSM is enabled, add "
        "provisioned pool hours per region and any backup storage."
    ),
    "security/managed-identity-federation": (
        "The federated credential references a placeholder AKS issuer. Identify the actual "
        "cluster and service account, then allocate node-hours and any paid services called by "
        "the workload. Count secret or storage requests at their destination once."
    ),
    "security/microsoft-defender-for-cloud": (
        "The workspace association and security contact leave paid plan coverage open. Export "
        "Defender plan settings and protected resource counts from the target subscription. "
        "Allocate only newly enabled coverage and any extra retention beyond the included log "
        "period."
    ),
    "security/pim-conditional-access": (
        "The template defines two security groups and a tag policy. Identify eligible "
        "administrators and users covered by actual PIM and Conditional Access policies, "
        "deduplicate users and count monthly licenses still needed after existing tenant "
        "entitlements."
    ),
    "security/policy-governance-landing-zone": (
        "The resource group initiative combines tag and location policies. Use compliance results "
        "to count affected resources by assignment. Size any remediation deployments and exported "
        "compliance data in GB separately from existing governed workloads."
    ),
    "storage/azure-elastic-san": (
        "The Premium LRS Elastic SAN provisions 1 TiB of base capacity. Apply its base capacity "
        "rate for the provisioned period and add only configured expansion TiB. The 256 GiB "
        "volume draws from that base allocation."
    ),
    "web/azure-web-pubsub": (
        "The hub selects one Free F1 unit. Measure peak concurrent connections and monthly "
        "messages against plan limits, then choose paid units if necessary. Use actual handler "
        "event counts and durations to size the external application endpoint."
    ),
    "web/static-website": (
        "The static app selects the Free tier. Use delivery reports to compare monthly outbound "
        "GB with the included allowance. Size a paid plan if required and add backend API "
        "executions, build minutes and optional DNS services separately."
    ),
}
