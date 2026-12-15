# Cost estimate for `networking/private-endpoint-hub`

**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $12.51 | $380.60 | $4,567.20 |
| Including example usage | $12.92 | $392.91 | $4,714.90 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_dns_resolver_inbound_endpoint.main`](../../terraform/dns-resolver.tf) | Zone 1 | Capacity · Private Resolver Inbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_private_dns_resolver_outbound_endpoint.main`](../../terraform/dns-resolver.tf) | Zone 1 | Capacity · Private Resolver Outbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.file.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.file.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.queue.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.queue.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.table.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.table.core.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.servicebus.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.servicebus.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.documents.azure.com"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.documents.azure.com"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.openai.azure.com"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.openai.azure.com"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.azurewebsites.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.azurewebsites.net"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns-zones.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns-zones.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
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

- `azurerm_private_dns_resolver_inbound_endpoint.main` — Inbound Endpoint billed for one full month in commercial Zone 1.
- `azurerm_private_dns_resolver_outbound_endpoint.main` — Outbound Endpoint billed for one full month in commercial Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.file.core.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.file.core.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.queue.core.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.queue.core.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.table.core.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.table.core.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.servicebus.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.servicebus.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.database.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.database.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.documents.azure.com"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.documents.azure.com"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.search.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.search.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.openai.azure.com"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.openai.azure.com"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurewebsites.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurewebsites.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurecr.io"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurecr.io"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_storage_account.main` — Example assumes StorageV2 Hot flat namespace blobs with 10 GB and 10,000 writes per account monthly.
- `azurerm_private_endpoint.storage_blob` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.storage_blob` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.
- `azurerm_private_endpoint.key_vault` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.key_vault` — Example uses 1 GB per direction per private endpoint monthly, no peering.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Networking_AzureDnsPrivateZones` — `MonthlyQueries`
- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`
- `Security_KeyVault` — `SecretOperations`
- `Storage_Accounts` — `CapacityGB`, `Transactions10K`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $12.52 | $380.80 | $4,569.62 |
| M (1×) | $12.92 | $392.91 | $4,714.90 |
| L (4×) | $15.27 | $464.33 | $5,571.98 |
| XL (10×) | $19.96 | $607.18 | $7,286.16 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price resolver endpoints and DNS forwarding rulesets. [`azurerm_private_dns_resolver.main`](../../terraform/dns-resolver.tf)
- Verify the DNS billing zone, allocated hours and any separate network or query charges. [`azurerm_private_dns_resolver_inbound_endpoint.main`](../../terraform/dns-resolver.tf), [`azurerm_private_dns_resolver_outbound_endpoint.main`](../../terraform/dns-resolver.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.file.core.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.queue.core.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.table.core.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.servicebus.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.documents.azure.com"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.openai.azure.com"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.azurewebsites.net"]`](../../terraform/dns-zones.tf), [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns-zones.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Price reads, retrieval, retention, snapshots, replication traffic and egress separately. [`azurerm_storage_account.main`](../../terraform/services.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.storage_blob`](../../terraform/services.tf), [`azurerm_private_endpoint.key_vault`](../../terraform/services.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/services.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
