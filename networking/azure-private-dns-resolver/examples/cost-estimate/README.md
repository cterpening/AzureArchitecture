# Cost estimate for `networking/azure-private-dns-resolver`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.92 | $180.00 | $2,160.00 |
| Including example usage | $6.37 | $193.80 | $2,325.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_dns_resolver_inbound_endpoint.main`](../../terraform/azure-private-dns-resolver.tf) | Zone 1 | Capacity · Private Resolver Inbound Endpoint (1) · 1 × $180.0 | $5.92 | $180.00 | $2,160.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_private_dns_resolver_inbound_endpoint.main` — Inbound Endpoint billed for one full month in commercial Zone 1.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The resolver declares one inbound endpoint. Match the deployment location to its billing zone and adjust the full-month assumption to actual usage. The outbound subnet is reserved space. Add outbound endpoints and forwarding rulesets only if deployed.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $5.92 | $180.00 | $2,160.00 |
| M (1×) | $6.37 | $193.80 | $2,325.60 |
| L (4×) | $9.09 | $276.60 | $3,319.20 |
| XL (10×) | $14.54 | $442.20 | $5,306.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Price resolver endpoints and DNS forwarding rulesets. [`azurerm_private_dns_resolver.main`](../../terraform/azure-private-dns-resolver.tf)
- Verify the DNS billing zone, allocated hours and any separate network or query charges. [`azurerm_private_dns_resolver_inbound_endpoint.main`](../../terraform/azure-private-dns-resolver.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
