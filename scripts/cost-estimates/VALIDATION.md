# Azure pricing validation for all 336 deployments

On December 14, 2026, the [published scenarios](../../catalog/cost-scenarios.csv) reconciled to the cent across **311 partial estimates at four sizes**. All 25 blocked cases kept blank amounts. The [coverage report](../../catalog/cost-validation.csv) lists each deployment and size. Start with the M rows and read the [scope findings](scope-checks.csv) before using a subtotal.

The [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) matched **64 comparisons across 43 deployments** after isolating the charges specified in the [observations](calculator-checks.csv). These include monthly product charges, individual meters and one equivalent usage calculation for Container Apps. Each of the other 268 priced deployments at M shares at least one identical set of billing inputs with a recorded comparison.

| Size | Direct rows | Same inputs | Retail only | Deployments with all priced rows covered by calculator comparisons |
|---|---:|---:|---:|---:|
| S | 3 | 424 | 619 | 99 |
| M | 64 | 645 | 337 | 150 |
| L | 4 | 425 | 617 | 100 |
| XL | 4 | 427 | 615 | 99 |
| **All sizes** | **75** | **1,921** | **2,188** | **448 of 1,244 priced combinations** |

- **Direct** identifies the inventory rows used in a recorded comparison. A product can combine several rows, such as a SQL license and compute or an endpoint and its data processing.
- **Same inputs** reuses a comparison only for an identical set of nonempty pricing fields on one resource. This includes the service, region or billing zone, tier, quantities and units. Only addresses, scenario names and notes are ignored. A reused result is not a separate calculator entry.
- **Retail only** covers rows checked by replay and Azure retail rates without a matching calculator observation. A blank amount means the estimate is blocked. Zero means a priced example really costs zero under its assumptions.

All estimates are incomplete. In particular, [79 deployments cover only logs or secrets](../../catalog/cost-blockers.md#logs-or-secrets-only). A match on those lines says nothing about the cost of running the application. Never add deployments or sizes together. They can share resources, dependencies and allowances.

## Costs outside the published scope

The [scope review](scope-checks.csv) gives 20 additional monthly amounts and flags deployment issues in eight cases, including two with amounts. It keeps the December 13 public USD [catalog](../../catalog/cost-estimates.md) as the baseline. The revised figures below are still partial and apply only to the stated configuration. Round once after combining unrounded charges.

| Example at M | Published USD | Additional USD | Revised partial USD | Assumption |
|---|---:|---:|---:|---|
| SAP internet connectivity | 266.45 | 210.24 | 476.69 | The [WAF v2 minimum](https://learn.microsoft.com/en-us/azure/application-gateway/understanding-pricing) applies for 730 hours. The public IP is already included. |
| AKS cross-region recovery | 905.45 | 50.69 | 956.14 | Add one West US 2 [Premium registry replica](https://azure.microsoft.com/en-us/pricing/details/container-registry/) at $1.6666 per day. Sync traffic is extra. |
| SQL automatic failover | 381.99 | 222.24 | 604.22 | Add two West US 2 vCores. Readable licensing adds another $145.95. Verify [standby eligibility](https://learn.microsoft.com/en-us/azure/azure-sql/database/standby-replica-how-to-configure?view=azuresql) and storage. |
| Massive-scale Virtual WAN | 2,011.08 | 2,817.80 | 4,828.88 | Add eight [ExpressRoute scale units and eight connections](https://azure.microsoft.com/en-us/pricing/details/virtual-wan/) plus four [regional load balancers](https://azure.microsoft.com/en-us/pricing/details/load-balancer/). Provider circuits, disks and traffic are extra. |
| Virtual WAN private DNS | 0.54 | 2,929.60 | 2,930.14 | The two-region example adds a hub, firewall, resolver endpoints, forwarding ruleset and private endpoint in each region. |
| SAP landscape | 1,205.00 | 6,025.01 | 7,230.01 | Moving from one site to the six-site example adds five Premium pools. Compute, replication and peering are extra. |

Nine WAF v2 gateways declare two instances manually or as an autoscale minimum. Each running gateway reserves 20 capacity units. Both East US and East US 2 showed $262.80 fixed plus 20 × 730 × $0.0144 = $210.24 in reserved capacity. The published rows cover the fixed fee alone. Allow **$473.04 per gateway** before traffic above the minimum. Count reserved capacity once when estimating higher usage.

A valid rate can still describe an unusable deployment. The [Traffic Manager example](../../networking/traffic-manager/README.md) selects B1 plans. Registering [native Web App endpoints](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-endpoint-types#web-apps-as-endpoints) requires Standard or higher. Two Linux S1 plans plus normal HTTPS probes bring this example to $144.27 including logs, before DNS queries. Review the deployment caveats for conflicting resource group names and multi-region Cosmos DB settings.

## Corrections

The following amounts are monthly **deployment subtotals** for the medium example. Fixed capacity changes carry through all four sizes. The two peering examples also vary with usage.

| Deployment | Previous USD | Revised USD | What changed |
|---|---:|---:|---|
| [SQL Managed Instance](../../database/sql-managed-instance/examples/cost-estimate/README.md) | 461.99 | 750.21 | Added SQL licensing for four vCores and removed the charge for the included 32 GB. |
| [SQL automatic failover](../../disaster-recovery/sql-auto-failover/examples/cost-estimate/README.md) | 236.04 | 381.99 | Added licensing for two vCores on the primary. Check partner capacity separately. |
| [Windows 365](../../compute/azure-virtual-desktop/windows-365/examples/cost-estimate/README.md) | 3.65 | 36.50 | One NAT gateway. |
| [Private AKS gateway cluster](../../networking/front-door-private-link/aks-gateway/cluster/examples/cost-estimate/README.md) | 578.09 | 610.94 | One NAT gateway. |
| [Secure egress](../../networking/nat-gateway-secure-egress/examples/cost-estimate/README.md) | 21.33 | 54.18 | One NAT gateway. |
| [Cross-tenant app](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) | 168.83 | 201.68 | One NAT gateway. |
| [Department routing](../../networking/virtual-wan/department-routing/examples/cost-estimate/README.md) | 196.30 | 409.62 | Two NAT gateways, two Linux appliances, two public IPs and eight peering ends. |
| [Massive-scale Virtual WAN](../../networking/virtual-wan/massive-scale/examples/cost-estimate/README.md) | 1,879.68 | 2,011.08 | Four NAT gateways across two regions. |
| [Routed appliances](../../networking/azure-route-server/routed-appliances/examples/cost-estimate/README.md) | 140.16 | 147.46 | Two static public IPv4 addresses from the example configuration. |
| [Dual-stack network](../../networking/ipv6-dual-stack/examples/cost-estimate/README.md) | 11.50 | 11.54 | Two peering ends. Optional probe VMs are disabled by default. |

## Reproduce the calculator sample

Select public Microsoft Customer Agreement pricing in USD with no discounts. Use East US 2 unless noted, 730 hours per average month and the M inventory unless a size is specified. Enter one configuration at a time. The figures below isolate **individual monthly charges** within the deployment. Use the recorded exclusions for SQL and the WAF fixed fee.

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
| WAF v2 fixed fee in either East US region, Standard public IPv4 in East US 2 | 262.80 / 3.65 | 262.80 / 3.65 |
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

Follow the [environment setup](README.md#reproduce-one-inventory). From the repository root, run the tests before regenerating the report.

```sh
python -m unittest discover -s scripts/cost-estimates -p "test*.py"
python scripts/cost-estimates/calculator_coverage.py
```

The tests use saved observations and local retail schedules. Repeat the manual comparisons when changing pricing inputs or rates. Record the exact sized pricing fields in `Inputs` and, for repeated resources, the chosen address in `Resource`. A change within a free tier must trigger review even if the displayed amount stays the same. The coverage generator writes only the coverage CSV.

- All 259 [catalog rates](../../catalog/cost-rates.csv) and five [pilot rates](../../web/signalr-realtime/examples/cost-estimate/retail.csv) matched the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) by meter and SKU on December 14.
- Repricing each of 311 partial deployments at S, M, L and XL reconciled 4,184 inventory rows and 3,732 daily, monthly and yearly amounts. All 25 blocked deployments retained blank amounts. Of the partial deployments, 79 cover only logging or secrets.
- The inventory reader resolved 22 additional Terraform iteration expressions. Another 63 remain unresolved across 41 deployments. Confirm test inputs in 33 deployments before relying on their counts or regions.
- Two East US 2 Linux VM rates end on January 31, 2027 at 23:59 UTC. Refresh the [F8s v2 gaming](../../industry/gaming-backend/examples/cost-estimate/README.md) and [B2s cross-tenant](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) rates for later usage. Annual figures extrapolate the snapshot.
