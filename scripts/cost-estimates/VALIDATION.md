# Azure pricing validation for all 336 deployments

On December 14, 2026, the [published scenarios](../../catalog/cost-scenarios.csv) reconciled to the cent across **311 partial estimates at four sizes**. All 25 blocked cases kept blank amounts. The [coverage report](../../catalog/cost-validation.csv) lists each deployment and size. Start with the M rows and read the [scope findings](scope-checks.csv) before using a subtotal.

The [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) matched **82 comparisons across 47 deployments** after isolating the charges specified in the [observations](calculator-checks.csv). These include monthly product charges, individual meters and one equivalent usage calculation for Container Apps. Each of the other 264 priced deployments at M shares at least one identical set of billing inputs with a recorded comparison.

| Size | Direct rows | Same inputs | Retail only | Deployments with all priced rows covered by calculator comparisons |
|---|---:|---:|---:|---:|
| S | 3 | 486 | 617 | 98 |
| M | 84 | 687 | 335 | 145 |
| L | 4 | 487 | 615 | 99 |
| XL | 4 | 489 | 613 | 98 |
| **All sizes** | **95** | **2,149** | **2,180** | **440 of 1,244 priced combinations** |

- **Direct** identifies the inventory rows used in a recorded comparison. A product can combine several rows, such as a SQL license and compute or an endpoint and its data processing.
- **Same inputs** reuses a comparison only for an identical set of nonempty pricing fields on one resource. This includes the service, region or billing zone, tier, quantities and units. Only addresses, scenario names and notes are ignored. A reused result is not a separate calculator entry.
- **Retail only** covers rows checked by replay and Azure retail rates without a matching calculator observation. A blank amount means the estimate is blocked. Zero means a priced example really costs zero under its assumptions.

All estimates are incomplete. In particular, [68 deployments cover only logs or secrets](../../catalog/cost-blockers.md#logs-or-secrets-only). A match on those lines says nothing about the cost of running the application. Never add deployments or sizes together. They can share resources, dependencies and allowances.

## High-cost calculator comparisons

On December 14, 2026, 18 additional observations covered 53 more M rows through direct checks and exact input matches. The [subtotal test](test_calculator.py) reconstructs these five examples at all four sizes from the comparable amounts. It counts each Terraform resource once and checks the result against the published monthly subtotal. The table uses East US 2, public USD pay-as-you-go pricing and 730 hours per month unless stated otherwise.

| Medium example | Matched charges in USD | Calculated USD | Published USD |
|---|---|---:|---:|
| [Azure VMware Solution](../../hybrid/azure-vmware-solution/examples/cost-estimate/README.md) | 3 AV36 VCF BYOL nodes together at 16,093.46 + 13.80 logs | 16,107.26 | 16,107.26 |
| [SAP Oracle production](../../industry/sap-on-azure/oracle-production/examples/cost-estimate/README.md) | 8 × 280.32 D8s v5 + 2 × 1,681.92 E32ds v5 + 2 × 122.88 P30 + 4 × 17.92 P10 + 2 × 235.52 P40 | 6,394.88 | 6,394.88 |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 4 × 1,203.77 per hub including inspection + 13.80 logs | 4,828.88 | 4,828.88 |
| [DDoS protection](../../networking/ddos-protection/examples/cost-estimate/README.md) | 2,943.55 network plan + 3.65 static public IPv4 + 13.80 logs | 2,961.00 | 2,961.00 |
| [DDoS security example](../../security/azure-ddos-ip-protection/examples/cost-estimate/README.md) | Same network plan + 13.80 logs, no public IP allocation in this inventory | 2,957.35 | 2,957.35 |

- For VMware, select **AV36**. The East US 2 default AV36P showed $17,942.91 for three nodes. Use the monthly figure for the selected SKU because the displayed hourly rate is rounded. [Portable VCF subscriptions](https://learn.microsoft.com/en-us/azure/azure-vmware/portable-vcf-licensing-reference) are extra.
- For SAP, use Linux Ubuntu compute and Premium SSD LRS data disks. The P10 match reuses an earlier observation. SAP and WAN both omit OS disks whose sizes are unspecified. Software licenses and traffic require separate inputs.
- For [Virtual WAN](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/), repeat the same test in East US 2 and West US 2. The $832.20 product with one connection includes a $182.50 hub, two ExpressRoute scale units at $613.20 together and one $36.50 connection. Use the three separate lines in the CSV. Each deployed hub has a second connection, bringing it to $868.70. Add $280.32 for two D4s v5 VMs, $18.25 for one Standard load balancer rule, $32.85 for NAT and $3.65 for IPv4. Zero the default 1,000 GB of load balancer processing to remove $5 of example traffic. Provider circuits remain separate.
- Both DDoS roots declare a [Network Protection plan](https://azure.microsoft.com/en-us/pricing/details/ddos-protection/) with no overage in this comparison. The name of the security example can be misleading. Check for an existing shared tenant plan before pricing another one.

## Changes from the all-scenario review

The [change log](scope-checks.csv) compares the medium subtotals against [the previous revision](https://github.com/cterpening/AzureArchitecture/tree/1dd3c804431e1bda7ecc5836aad7d66de9d6d0f8). **28 deployments gained 60 priced rows**. The charges in the published column already include these changes. Never add a previous supplement to the new subtotal. The alternative column gives a separate subtotal for a different billing assumption.

| Deployment | Previous USD | Published USD | Newly included charges |
|---|---:|---:|---|
| [VMware Solution](../../hybrid/azure-vmware-solution/examples/cost-estimate/README.md) | 13.80 | 16,107.26 | Three AV36 hosts for 730 hours each. Obtain [portable VMware Cloud Foundation licenses](https://learn.microsoft.com/en-us/azure/azure-vmware/portable-vcf-licensing-reference) separately. |
| [Virtual WAN private DNS](../../networking/virtual-wan/private-link-dns/examples/cost-estimate/README.md) | 0.54 | 2,930.14 | The linked two-region example adds one hub, secured hub firewall, resolver pair, ruleset and private endpoint per region. The shared zone and queries count once. |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 2,011.08 | 4,828.88 | Eight [ExpressRoute scale units and eight connections](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/) plus four [regional load balancers](https://azure.microsoft.com/en-us/pricing/details/load-balancer/). Provider circuits, disks and traffic are extra. |
| [SAP internet connectivity](../../industry/sap-on-azure/internet-connectivity/examples/cost-estimate/README.md) | 266.45 | 476.69 | Two WAF v2 instances reserve 20 capacity units. The public IP was already included. |
| [AKS cross-region recovery](../../disaster-recovery/aks-cross-region/examples/cost-estimate/README.md) | 905.45 | 956.14 | One West US 2 [Premium registry replica](https://azure.microsoft.com/en-us/pricing/details/container-registry/) at $1.6666 per day. Sync traffic is extra. |
| [Cosmos DB multi-region](../../data/cosmos-db-multi-region/examples/cost-estimate/README.md) | 11.53 | 198.41 | Two dedicated 400 RU/s containers in two writable regions at $0.016 per 100 RU/s-hour. Add storage and transfer. |
| [SQL automatic failover](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | 381.99 | 750.17 | The West US 2 partner mirrors two General Purpose vCores, with licensing on both readable copies. |

The [input review](../../catalog/cost-input-review.csv) records the source and next input for each of the 25 previously blocked deployments and the 79 previously limited to logs or secrets. Eleven gained capacity charges. The remaining 68 still need usage, a supported configuration or other inputs. In particular, East US 2 is outside the [published Payment HSM region list](https://learn.microsoft.com/en-us/azure/payment-hsm/support-guide), and two vCores per node fall below the [Cosmos DB for PostgreSQL multi-node minimum](https://learn.microsoft.com/en-us/azure/cosmos-db/postgresql/resources-compute).

Nine WAF v2 gateways declare two instances manually or as an autoscale minimum. Both East US and East US 2 showed $262.80 fixed plus 20 × 730 × $0.0144 = $210.24 in [reserved capacity](https://learn.microsoft.com/en-us/azure/application-gateway/understanding-pricing). The subtotal includes **$473.04 per gateway**. For higher usage, add only the capacity above the minimum in each hour.

The [95-case follow-up](EVIDENCE.md) added one Spring Apps base group for each of two eligible existing service examples. The medium subtotals assume 730 hours and a fully consumed shared grant. Basic increased from $13.80 to $184.62 and Standard from $13.83 to $437.23. The [evidence plan](evidence-plan.csv) identifies how to verify the grant and how to obtain inputs for all remaining cases.

### Alternative assumptions and deployment checks

- Review the [grant, region and capacity alternatives](EVIDENCE.md#alternatives-to-the-published-medium-subtotal) for Spring Apps, Payment HSM and both Cosmos DB configurations. The 44 [optional](optional-rates.csv) and [usage](usage-rates.csv) rate records matched separate retail meter and SKU lookups. These records are outside the 288 published rate records.
- The SQL failover group has no [standby designation](https://learn.microsoft.com/en-us/azure/azure-sql/database/standby-replica-how-to-configure?view=azuresql). With verified standby relief, only the secondary license drops out and the partial subtotal becomes $604.22. Use unrounded quantities for every period. Storage, replication traffic and backups still need inputs.
- The [OpenShift example](../../compute/azure-red-hat-openshift/examples/cost-estimate/README.md) includes VM compute and logs at $1,275.24. The [worker license](https://azure.microsoft.com/en-us/pricing/details/openshift/) adds three four-core units × $0.171 × 730 = $374.49, giving **$1,649.73** before disks and networking. Its retail meter has an empty region field, so the license is shown separately from the region-specific catalog.
- The [SAP landscape](../../industry/sap-on-azure/landscape/examples/cost-estimate/README.md) prices a single site at $1,205.00. A six-site deployment requires five more Premium pools, bringing pool capacity to $7,230.01. Price compute, peering and replication separately.
- [Traffic Manager](../../networking/traffic-manager/README.md) cannot register the selected B1 plans as native Web App endpoints. The Linux S1 alternative with HTTPS monitoring costs $144.27 including logs, before DNS. [Deployment stamps](../../reliability/deployment-stamps/examples/cost-estimate/README.md) places both sites in East US 2. [Each profile supports one native Web App per region](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types#web-apps-as-endpoints). These examples exclude monitoring until eligible endpoints are specified.
- See each deployment check for regional resource group name conflicts and incompatible multi-region settings. These reviews use the supplied architecture inputs. They do not certify deployability.

## Earlier SQL and network corrections

These monthly medium subtotals show the cumulative revisions from the original comparison. Fixed capacity changes carry through all four sizes. The two peering examples also vary with usage.

| Deployment | Previous USD | Revised USD | What changed |
|---|---:|---:|---|
| [SQL Managed Instance](../../database/sql-managed-instance/examples/cost-estimate/README.md) | 461.99 | 750.21 | Added SQL licensing for four vCores and removed the charge for the included 32 GB. |
| [SQL automatic failover](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | 236.04 | 750.17 | Included primary licensing and both compute and licensing for the matching secondary. |
| [Windows 365](../../compute/azure-virtual-desktop/windows-365/examples/cost-estimate/README.md) | 3.65 | 36.50 | One NAT gateway. |
| [Private AKS gateway cluster](../../networking/front-door-private-link/aks-gateway/cluster/examples/cost-estimate/README.md) | 578.09 | 610.94 | One NAT gateway. |
| [Secure egress](../../networking/nat-gateway-secure-egress/examples/cost-estimate/README.md) | 21.33 | 54.18 | One NAT gateway. |
| [Cross-tenant app](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) | 168.83 | 201.68 | One NAT gateway. |
| [Department routing](../../networking/virtual-wan/department-routing/examples/cost-estimate/README.md) | 196.30 | 409.62 | Two NAT gateways, two Linux appliances, two public IPs and eight peering ends. |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 1,879.68 | 4,828.88 | Four NAT gateways, gateway scale units, connections and regional load balancers. |
| [Routed appliances](../../networking/azure-route-server/routed-appliances/examples/cost-estimate/README.md) | 140.16 | 147.46 | Two static public IPv4 addresses from the example configuration. |
| [Dual-stack network](../../networking/ipv6-dual-stack/examples/cost-estimate/README.md) | 11.50 | 11.54 | Two peering ends. Optional probe VMs are disabled by default. |

## Reproduce the calculator sample

Select public Microsoft Customer Agreement pricing in USD with no discounts. Use East US 2 unless noted, 730 hours per average month and the M inventory unless a size is specified. Enter one configuration at a time. The figures below isolate **individual monthly charges** within the deployment. Use the recorded storage exclusions for SQL.

| Calculator selection | Catalog USD | Comparable calculator USD |
|---|---:|---:|
| Managed Instance General Purpose Gen5, four vCores, license included, 32 GB | 736.38 | 736.38 |
| SQL Database General Purpose Gen5, two vCores, license included | 368.19 | 368.19 |
| SQL Database Hyperscale Gen5, two vCores, no replicas | 266.68 | 266.68 |
| SQL Database Standard S0, East US | 14.72 | 14.72 |
| API Management Developer, one unit, East US and East US 2 separately | 48.03 each | 48.03 each |
| API Management Consumption, two million operations | 3.50 | 3.50 |
| Cosmos DB serverless, 1 million RUs and 1 GB at M, four times each at L | 0.50 / 2.00 | 0.50 / 2.00 |
| Analytics Logs, 2.5 / 10 / 40 / 100 GB at S / M / L / XL | 0.00 / 13.80 / 96.60 / 262.20 | 0.00 / 13.80 / 96.60 / 262.20 |
| Standard NAT Gateway, one gateway, no processed GB | 32.85 | 32.85 |
| Azure Firewall, one logical unit, Standard / Premium, no processed GB | 912.50 / 1,277.50 | 912.50 / 1,277.50 |
| Search capacity under Foundry IQ, one Standard S1 unit, semantic ranking off | 245.28 | 245.28 |
| Container Registry Basic / Standard, one registry for 30.41666667 days | 5.07 / 20.28 | 5.07 / 20.28 |
| Service Bus Standard, one base charge | 9.81 | 9.81 |
| Event Grid Basic, one million operations with one 100,000-operation allowance | 0.54 | 0.54 |
| Analytics Logs, East US and West US 2, same four sizes | 0.00 / 11.50 / 80.50 / 218.50 | 0.00 / 11.50 / 80.50 / 218.50 |
| NetApp Files, 4 TiB Standard in East US and East US 2, Premium in East US 2 and West US 2 | 604.00 / 1,205.00 | 604.00 / 1,205.00 |
| Regional GPT-4o-1120 in East US and East US 2, GPT-4o mini in East US, 1M uncached input and 250k output tokens | 5.50 / 0.33 | 5.50 / 0.33 |
| Text-Embedding-3-Large, 1M in either East US region, 10M in East US | 0.14 / 1.43 | 0.14 / 1.43 |
| Service Bus Premium, one messaging unit per namespace, East US 2 and West US 2 | 677.08 each | 677.08 each |
| Private Link, one endpoint, 1 GB each way, East US, East US 2 and Central US | 7.32 each | 7.32 each |
| Linux App Service B1 and 10,000 Standard Key Vault operations in either East US region | 12.41 / 0.03 | 12.41 / 0.03 |
| Windows D2s v5 and D8s v5 per VM, license included | 137.24 / 548.96 | 137.24 / 548.96 |
| Linux D2s v5 and D4s v5 per VM | 70.08 / 140.16 | 70.08 / 140.16 |
| Premium SSD LRS P6, P10 and P20, one disk | 9.28 / 17.92 / 66.56 | 9.28 / 17.92 / 66.56 |
| WAF v2 with 20 reserved units in either East US region, Standard public IPv4 in East US 2 | 473.04 / 3.65 | 473.04 / 3.65 |
| Private DNS, one Zone 1 hosted zone with 100,000 queries | 0.54 | 0.54 |
| Sentinel Analytics tier, 10 GB, no trial credit | 47.60 | 47.60 |
| Front Door Premium, North America, 100,000 requests, 10 GB to clients and 1 GB to origin | 331.00 | 331.00 |
| Hot flat namespace block blobs, LRS, 10 GB and 10,000 writes, East US and East US 2 | 0.26 / 0.23 | 0.26 / 0.23 |
| Container Apps active usage in East US with shared grants exhausted | 1.80 | 1.80 |

The calculator displayed $736.48 for Managed Instance including $0.10 in restore storage. The [first 32 GB of instance storage are included](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/frequently-asked-questions-faq?view=azuresql). The failover primary displayed $368.49 including $0.23 of data storage and $0.07 of log storage. Hyperscale displayed $269.18 including $2.50 of storage. Confirm the actual storage and backup inputs before using these amounts in a budget.

For the two explicit [license-included](https://azure.microsoft.com/en-us/pricing/details/azure-sql-database/single/) General Purpose configurations, the license adds $0.099966 per vCore-hour to regional compute. [SQL Ledger](../../database/sql-ledger/examples/cost-estimate/README.md) leaves its license choice open. Confirm that choice before adding a charge. The [NAT Gateway](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) comparison covers provisioned hours only. Processing, bandwidth and IP addresses require separate checks.

### Combining charges

- The [basic web application](../../web/basic-web-application/examples/cost-estimate/README.md) totals $38.66 for its four M rows. Linux B1 costs $12.41, SQL S0 $14.72, logs $11.50 and Key Vault $0.03. The S0 observation comes from the identical database example.
- Two [Service Bus namespaces](../../integration/azure-service-bus-geo-dr/examples/cost-estimate/README.md) cost $1,354.15 together before logs. Each rounds to $677.08 separately. Similarly, two GPT-4o mini charges of $0.165 total $0.33. The model selectors for mini and embeddings cannot confirm version availability. Do not infer GPT-5.1 rates from another deployment type.
- The [cross-region NetApp example](../../storage/netapp-cross-region/examples/cost-estimate/README.md) includes two pools at $2,410.00 combined before logs. Replication depends on transferred bytes. Private Link processing is distinct from global peering. Price both peering ends when a traffic path and volume are known.
- The calculator offers a request-based control for [Container Apps consumption](https://learn.microsoft.com/en-us/azure/container-apps/billing). To check the job's active meters, use one concurrent request, 60 seconds, one vCPU and 2 GiB. With the full grant, 1,000 executions cost $0. Enter 4,000 to absorb the automatic grant and leave the same billable seconds as 1,000 runs with grants exhausted. The result is $1.44 for CPU and $0.36 for memory. This checks the meters only.

## Reproduce the offline checks

See [automated regression checks](AUTOMATION.md) for the public suite and weekly [live rate audit](RATE_WATCH.md). For full replay, follow the [environment setup](README.md#reproduce-one-inventory). From the repository root, run the tests before regenerating the report.

```sh
python -m unittest discover -s scripts/cost-estimates -p "test*.py"
python scripts/cost-estimates/calculator_coverage.py
```

The tests use saved observations and local retail schedules. Repeat the manual comparisons when changing pricing inputs or rates. Record the exact sized pricing fields in `Inputs` and, for repeated resources, the chosen address in `Resource`. A change within a free tier must trigger review even if the displayed amount stays the same. The coverage generator writes only the coverage CSV.

- All 283 [catalog rates](../../catalog/cost-rates.csv) and five [pilot rates](../../web/signalr-realtime/examples/cost-estimate/retail.csv) matched the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) by meter and SKU on December 14.
- Repricing each of 311 partial deployments at S, M, L and XL reconciled 4,424 inventory rows and 3,732 daily, monthly and yearly amounts. All 25 blocked deployments retained blank amounts. Of the partial deployments, 68 cover only logging or secrets.
- The inventory reader still reports 60 unresolved iteration or count expressions across 39 deployments. Confirm test inputs in 33 deployments before relying on their counts or regions.
- Three East US 2 Linux VM rates end on January 31, 2027 at 23:59 UTC. Refresh the [F8s v2 gaming](../../industry/gaming-backend/examples/cost-estimate/README.md), [D11 v2 Data Explorer](../../data/azure-data-explorer/examples/cost-estimate/README.md) and [B2s cross-tenant](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) rates for later usage. Annual figures extrapolate the snapshot.
