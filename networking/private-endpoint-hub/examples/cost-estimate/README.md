# Cost estimate for `networking/private-endpoint-hub`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.48 | $14.60 | $175.20 |
| Including example usage | $0.87 | $26.43 | $317.14 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_storage_account.main`](../../terraform/services.tf) | eastus | Example · Hot LRS Data Stored (1 GB/Month) · 10 × $0.0208 | $0.01 | $0.21 | $2.50 |
| [`azurerm_storage_account.main`](../../terraform/services.tf) | eastus | Example · Hot LRS Write Operations (10K) · 1 × $0.05 | $0.001644 | $0.05 | $0.60 |
| [`azurerm_private_endpoint.storage_blob`](../../terraform/services.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.storage_blob`](../../terraform/services.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.storage_blob`](../../terraform/services.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_key_vault.main`](../../terraform/services.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_private_endpoint.key_vault`](../../terraform/services.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.key_vault`](../../terraform/services.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.key_vault`](../../terraform/services.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_private_endpoint.storage_blob` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.storage_blob` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_private_endpoint.key_vault` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.key_vault` — Example uses 1 GB per direction per private endpoint monthly, no peering.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Provide the instance map and locations for for_each. [`azurerm_private_dns_zone.zones`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone_virtual_network_link.hub`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone_virtual_network_link.spokes`](../../terraform/dns-zones.tf)
- Price resolver endpoints and DNS forwarding rulesets. [`azurerm_private_dns_resolver.main`](../../terraform/dns-resolver.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/services.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.storage_blob`](../../terraform/services.tf), [`azurerm_private_endpoint.key_vault`](../../terraform/services.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/services.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
