# Cost estimate for `networking/nat-gateway-secure-egress`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.32 | $40.15 | $481.80 |
| Including example usage | $1.78 | $54.18 | $650.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_public_ip.nat`](../../terraform/nat-gateway-secure-egress.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_nat_gateway.main`](../../terraform/nat-gateway-secure-egress.tf) | Global | Capacity · Standard Gateway (1 Hour) · 730 × $0.045 | $1.08 | $32.85 | $394.20 |
| [`azurerm_public_ip.bastion`](../../terraform/nat-gateway-secure-egress.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_storage_account.flow_logs`](../../terraform/nat-gateway-secure-egress.tf) | eastus2 | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0184 | $0.01 | $0.18 | $2.21 |
| [`azurerm_storage_account.flow_logs`](../../terraform/nat-gateway-secure-egress.tf) | eastus2 | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_public_ip.nat` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_nat_gateway.main` — Assume 730 total provisioned hours. Standard NAT Gateway at the Global rate, charged once per gateway.
- `azurerm_public_ip.bastion` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_storage_account.flow_logs` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.32 | $40.21 | $482.50 |
| M (1×) | $1.78 | $54.18 | $650.21 |
| L (4×) | $4.53 | $137.69 | $1,652.23 |
| XL (10×) | $10.02 | $304.69 | $3,656.28 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check prefix size and avoid double counting allocated IPs. [`azurerm_public_ip_prefix.nat`](../../terraform/nat-gateway-secure-egress.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.nat`](../../terraform/nat-gateway-secure-egress.tf), [`azurerm_public_ip.bastion`](../../terraform/nat-gateway-secure-egress.tf)
- Measure outbound and return GB processed. Check bandwidth and public IP costs separately, counting each address only once. [`azurerm_nat_gateway.main`](../../terraform/nat-gateway-secure-egress.tf)
- Check Bastion tier, scale units, hours and outbound traffic. [`azurerm_bastion_host.main`](../../terraform/nat-gateway-secure-egress.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.flow_logs`](../../terraform/nat-gateway-secure-egress.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
