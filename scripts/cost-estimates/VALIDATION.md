# Azure Pricing Calculator comparison

On December 14, 2026, all **21 sampled charges across 15 deployments** matched the [Azure Pricing Calculator](https://azure.microsoft.com/en-us/pricing/calculator/) to the cent after matching the scopes below. The [sample file](calculator-checks.csv) records the product settings, region, size, displayed product amount and comparable amount. The [catalog](../../catalog/cost-estimates.md) uses December 13 public USD consumption rates. All deployment estimates remain partial.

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

Select public Microsoft Customer Agreement pricing in USD with no discounts. Use East US 2 unless noted, 730 hours per average month and the M inventory unless a size is specified. Enter one configuration at a time. The figures below isolate **individual monthly charges** within the deployment. For SQL, exclude only the additional storage lines shown below.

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

The calculator displayed $736.48 for Managed Instance including $0.10 in restore storage. The [first 32 GB of instance storage are included](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/frequently-asked-questions-faq?view=azuresql). The failover primary displayed $368.49 including $0.23 of data storage and $0.07 of log storage. Hyperscale displayed $269.18 including $2.50 of storage. Confirm the actual storage and backup inputs before using these amounts in a budget.

For the two explicit [license-included](https://azure.microsoft.com/en-us/pricing/details/azure-sql-database/single/) General Purpose configurations, the license adds $0.099966 per vCore-hour to regional compute. [SQL Ledger](../../database/sql-ledger/examples/cost-estimate/README.md) leaves its license choice open. Confirm that choice before adding a charge. The [NAT Gateway](https://azure.microsoft.com/en-us/pricing/details/azure-nat-gateway/) comparison covers provisioned hours only. Processing, bandwidth and IP addresses require separate checks.

## What the offline checks cover

Run the [reproduction steps](README.md#rebuild-the-comparison) before refreshing the sample. From the repository root, run the following command to reprice the sample from the checked-in inventories and compare each result to the recorded calculator amount.

```sh
python -m unittest discover -s scripts/cost-estimates -p "test_calculator.py"
```

The test uses saved observations. Repeat the manual calculator checks when changing rates or configurations. Record new observations and review differences before updating expected amounts.

- All 259 [catalog rates](../../catalog/cost-rates.csv) and five [pilot rates](../../web/signalr-realtime/examples/cost-estimate/retail.csv) matched the [Azure Retail Prices API](https://learn.microsoft.com/en-us/rest/api/cost-management/retail-prices/azure-retail-prices) by meter and SKU on December 14.
- Repricing each of 311 partial deployments at S, M, L and XL reconciled 4,184 inventory rows and 3,732 daily, monthly and yearly amounts. All 25 blocked deployments retained blank amounts. Of the partial deployments, 79 cover only logging or secrets.
- The inventory reader resolved 22 additional Terraform iteration expressions. Another 63 remain unresolved across 41 deployments. Confirm test inputs in 33 deployments before relying on their counts or regions.
- Two East US 2 Linux VM rates end on January 31, 2027 at 23:59 UTC. Refresh the [F8s v2 gaming](../../industry/gaming-backend/examples/cost-estimate/README.md) and [B2s cross-tenant](../../networking/private-endpoint-hub/cross-tenant-app/examples/cost-estimate/README.md) rates for later usage. Annual figures extrapolate the snapshot.

Prioritize the next sample by billing rule. Start with provisioned NetApp Files capacity, multi-region peering and model token charges. For [blocked or narrowly priced cases](../../catalog/cost-blockers.md), first collect the missing deployment and consumption inputs.
