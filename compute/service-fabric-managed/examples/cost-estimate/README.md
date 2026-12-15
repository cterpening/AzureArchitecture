# Cost estimate for `compute/service-fabric-managed`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $14.84 | $451.28 | $5,415.41 |
| Including example usage | $15.29 | $465.08 | $5,581.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf) | eastus2 | Capacity · D2s v3 (1 Hour) · 2,190 × $0.188 | $13.54 | $411.72 | $4,940.64 |
| [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf) | Global | Capacity · Standard Included LB Rules and Outbound Rules (1 Hour) · 730 × $0.025 | $0.60 | $18.25 | $219.00 |
| [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf) | eastus2 | Capacity · S10 LRS Disk (1/Month) · 3 × $5.888 | $0.58 | $17.66 | $211.97 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_service_fabric_managed_cluster.main` — Windows Server PAYG based on the declared Service Fabric nodes for 730 hours per node.
- `azurerm_service_fabric_managed_cluster.main` — One default Standard regional load balancer for 730 hours. Assume the gateway ports, TCP 443 and any outbound rule fit the first five rules.
- `azurerm_service_fabric_managed_cluster.main` — One Standard static public IPv4 address on the managed cluster load balancer for 730 hours, shared by all nodes.
- `azurerm_service_fabric_managed_cluster.main` — One 128 GiB Standard HDD LRS (S10) data disk per node for one month. Assume the AzureRM 3.x Standard_LRS default when the type is omitted.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The Basic cluster includes three D2s_v3 Windows Server 2022 nodes, three 128 GiB S10 data disks and one managed load balancer with a public IPv4 address. Confirm the data disk type and network configuration. Add OS disks, disk transactions and processed GB separately.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $14.84 | $451.28 | $5,415.41 |
| M (1×) | $15.29 | $465.08 | $5,581.01 |
| L (4×) | $18.01 | $547.88 | $6,574.61 |
| XL (10×) | $23.46 | $713.48 | $8,561.81 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify the managed frontend and add processed GB and any rules above five. [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf)
- Confirm deployed disk tiers. Add OS disks by actual size and tier, disk transactions, backup and outbound transfer separately. [`azurerm_service_fabric_managed_cluster.main`](../../terraform/sf.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
