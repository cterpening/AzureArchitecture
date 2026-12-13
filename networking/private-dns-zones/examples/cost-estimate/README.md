# Cost estimate for `networking/private-dns-zones`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.08 | $2.50 | $30.00 |
| Including example usage | $0.54 | $16.54 | $198.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/dns.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/dns.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/dns.tf) | Global | Example · Intra-Region Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/dns.tf) | Global | Example · Intra-Region Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns.tf) | Zone 1 | Capacity · Private Zone (1) · 1 × $0.5 | $0.02 | $0.50 | $6.00 |
| [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns.tf) | Zone 1 | Example · Private Queries (1M) · 0.1 × $0.4 | $0.001315 | $0.04 | $0.48 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_virtual_network_peering.hub_to_spoke` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_virtual_network_peering.spoke_to_hub` — Example assumes same-region peering and 1 GB per direction monthly at this end.
- `azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.database.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.database.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.search.windows.net"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.search.windows.net"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurecr.io"]` — Hosted private zones for one month, assuming commercial billing Zone 1.
- `azurerm_private_dns_zone.zones["privatelink.azurecr.io"]` — Example assumes 100,000 monthly queries per private zone in Zone 1.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Confirm remote regions and price matching traffic at each remote end. [`azurerm_virtual_network_peering.hub_to_spoke`](../../terraform/dns.tf), [`azurerm_virtual_network_peering.spoke_to_hub`](../../terraform/dns.tf)
- Verify Zone 1 and pool all private zones and queries by subscription for tier pricing. [`azurerm_private_dns_zone.zones["privatelink.blob.core.windows.net"]`](../../terraform/dns.tf), [`azurerm_private_dns_zone.zones["privatelink.database.windows.net"]`](../../terraform/dns.tf), [`azurerm_private_dns_zone.zones["privatelink.vaultcore.azure.net"]`](../../terraform/dns.tf), [`azurerm_private_dns_zone.zones["privatelink.search.windows.net"]`](../../terraform/dns.tf), [`azurerm_private_dns_zone.zones["privatelink.azurecr.io"]`](../../terraform/dns.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
