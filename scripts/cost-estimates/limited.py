"""Sizing guidance for starters whose first estimate covers only logs or secrets."""

GUIDANCE = {
    "ai-ml/ai-foundry-llm-fine-tuning": (
        "The fine-tuning hub references a hierarchical account for default storage. Confirm a "
        "supported flat default account before deployment. Price it separately if training data "
        "stays in the lake. Check training compute and model hosting hours."
    ),
    "ai-ml/aml-batch-inference": (
        "The batch inference workspace references a hierarchical account for default storage. "
        "Confirm a supported flat default account and include its cost alongside the data lake. "
        "Measure batch node-hours and output retention separately."
    ),
    "data/real-time-analytics-stream-analytics": (
        "Blob versioning conflicts with the hierarchical namespace. Resolve the storage "
        "design before deployment and review retained data separately."
    ),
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
    "ai-ml/mlops-v2": (
        "The template uses the same hierarchical account for the data lake, blob versioning "
        "and default Machine Learning workspace storage. The last two require flat storage. "
        "Resolve the conflict before deployment. The estimate excludes any new workspace "
        "account, compute instance, persistent disk and load balancer."
    ),
    "ai-ml/openai-assistants": (
        "Microsoft lists August 26, 2026 as the Assistants API sunset date. The model rows "
        "illustrate token charges only. Review the migration to the Responses API or Foundry "
        "Agents and price tool calls, search and stored files for the replacement."
    ),
    "ai-ml/cognitive-services": (
        "The S0 multi-service account leaves the API mix open. Export monthly calls by operation "
        "and split them into the applicable units, such as images, text records or audio hours, "
        "before applying each API's tiers."
    ),
    "compute/aks-fleet-manager": (
        "The hub profile creates a single-node Standard AKS cluster. Its management fee is "
        "included. Verify the platform-selected node size, disk and network usage. Resolve "
        "member IDs and exclude existing cluster costs already allocated elsewhere."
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
        "The fleet has no hub profile and incurs no hub management charge. Count additional "
        "member node hours and disks only if joining the fleet requires more capacity."
    ),
    "compute/azure-red-hat-openshift": (
        "The estimate includes three control nodes with a 1,024 GiB P30 disk each and three "
        "worker VMs. OpenShift licenses for three four-core workers at $0.171 per hour for "
        "730 hours add $374.49. The resulting $2,018.37 monthly example still excludes the "
        "three 128 GiB worker disks, application volumes, ingress and scaling. Confirm the "
        "worker disk tier before adding those charges."
    ),
    "compute/azure-spring-apps": (
        "The Basic group includes two vCPUs and 4 GB per running service. The B0 app has no "
        "deployment profile. Obtain replica counts and quotas to check overage. Only existing "
        "customers are eligible. Plan migration before March 31, 2028."
    ),
    "compute/azure-spring-apps-v2": (
        "Both S0 Java replicas at 0.5 vCPU and 1 GiB each fit in one Standard group of six "
        "vCPUs and 12 GB. Check other apps sharing the service before adding overage. Only "
        "existing customers are eligible. Plan migration before March 31, 2028."
    ),
    "compute/service-fabric-managed": (
        "The Basic cluster includes three D2s_v3 Windows Server 2022 nodes, three 128 GiB S10 "
        "data disks and one managed load balancer with a public IPv4 address. Confirm the "
        "data disk type and network configuration. Add OS disks, disk transactions and "
        "processed GB separately."
    ),
    "data/azure-data-explorer": (
        "One Dev D11 v2 node is priced at 730 hours with no development tier service "
        "markup. Verify running hours and VM availability. Measure compressed ingestion, "
        "30 days of retained data and seven days of hot cache."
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
        "Microsoft no longer allows new Purview data governance accounts. For an existing "
        "account, verify the billing model and measure Data Map capacity unit hours or governed "
        "assets plus billable processing. Price a replacement separately for new deployments."
    ),
    "data/azure-synapse-analytics": (
        "The Synapse workspace uses an LRS hierarchical lake. Sum serverless SQL bytes processed "
        "per query into monthly TB and measure average lake GB and read and write operations. Add "
        "dedicated pool hours only if provisioned."
    ),
    "data/cosmos-db-multi-region": (
        "The example provisions 400 RU/s on each of two dedicated containers. Both East US "
        "and West US use multi-write pricing. Replace these quantities if the plan "
        "switches to shared throughput or autoscale. Measure stored GB, backup overages "
        "and replication traffic by region."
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
        "The published four-vCore subtotal assumes Azure Hybrid Benefit under BasePrice. "
        "Verify eligible license coverage. Without it, add the license-included charge of "
        "$291.90 for 2,920 vCore-hours. The first 32 GB are included."
    ),
    "database/mysql-flexible-server": (
        "The B1ms subtotal excludes storage. A 20 GiB LRS example adds $2.30 monthly. Confirm "
        "provisioned capacity and review paid MySQL 8.0 Extended Support from February 1, 2027."
    ),
    "database/mysql-flexible-ha": (
        "The two-server compute subtotal excludes storage. A 20 GiB zone-redundant storage "
        "example adds $4.60 monthly. Confirm the size and review paid MySQL 8.0 Extended Support "
        "from February 1, 2027."
    ),
    "database/cosmos-db-postgresql": (
        "The example sets two vCores per node and 128 GiB per worker. The multi-node limits "
        "start at four vCores per node and 512 GiB per worker. Check service eligibility and "
        "select a supported size before including any compute or storage charge."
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
        "The five-minute log alert fee is included once. Its 15-minute query window does "
        "not change the evaluation frequency. Measure other time series, query costs and "
        "email deliveries. Count shared App Insights ingestion once."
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
        "Lab Services is closed to new customers and retires on June 28, 2027. For an eligible "
        "subscription, count scheduled and extra hours for five Classic Fsv2 Windows seats, "
        "including idle time before shutdown. Size a replacement for longer-term classroom use."
    ),
    "devops/monitor-alerts-action-groups": (
        "The published subtotal includes one five-minute error log rule. Measure CPU time "
        "series, additional dimensions and action group deliveries. Apply the available "
        "notification allowance once."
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
        "Three AV36 management hosts are priced for 730 hours each. Confirm the portable VCF "
        "license cost separately. Add connectivity, additional hosts and transfer. Verify "
        "availability and the AV36 migration plan."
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
    "industry/sap-on-azure": (
        "All six Linux VMs use the SUSE sles-sap-15-sp5 image. The compute rates exclude "
        "SUSE software and SAP licenses. Check subscription eligibility and add any image "
        "charges for two VMs each at 4, 8 and 16 vCPUs. The two Standard load balancers "
        "include their configured rules. Add processed traffic separately."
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
        "The estimate includes Policy Analytics for one full month. Verify enabled hours "
        "independently of firewall count. Price firewall deployment, policy management and "
        "processed GB separately. Count log ingestion once."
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
        "The initial rule band covers the internal balancer's one TCP rule on port 80 for "
        "730 hours. Add processed GB from metrics. Size backend machines separately."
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
        "Verify the two D2s_v5 appliances, two public IPs and two NAT gateways against the "
        "topology. Add disk charges and NAT processing. Replace peering examples with measured "
        "GB and check hub traffic and any enabled ExpressRoute capacity."
    ),
    "security/azure-attestation": (
        "Microsoft Azure Attestation is free. Measure billable diagnostics and retention. "
        "Price confidential compute hosts by VM size and hours with their owning applications."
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
        "The embedded deployment specifies one payShield10K_LMK1_CPS60 payment HSM. The "
        "supported regions do not list East US 2. Confirm an approved region, device count, "
        "redundancy and term before quoting."
    ),
    "security/defender-for-cloud": (
        "The subscription enables six Defender plans. Verify whether Resource Manager is billed "
        "per subscription or per transaction. Count newly covered VMs, SQL resources, container "
        "vCores, storage accounts and vaults by plan."
    ),
    "security/entra-external-id": (
        "Only existing Azure AD B2C customers can create this Premium P1 tenant. Verify "
        "eligibility and count distinct monthly active users and separately billed authentication "
        "events. For new customers, price an External ID migration separately."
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
    "storage/azure-file-sync": (
        "The single pay-as-you-go share has a 50 GiB quota. XL caps stored data at 50 GiB "
        "and scales writes to 100,000. Its 20 registered servers include one free server. "
        "XL illustrates the price at the limit. A full share can stop sync. "
        "Leave space for growth or increase the quota."
    ),
    "storage/azure-container-storage": (
        "The three L8s v3 nodes include their local NVMe capacity. Confirm the extension version "
        "and storage pool configuration. Azure Container Storage 2.x has no orchestration fee. "
        "Include any Elastic SAN capacity and other backing storage separately."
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
