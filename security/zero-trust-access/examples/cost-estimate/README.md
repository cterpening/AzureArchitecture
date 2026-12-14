# Cost estimate for `security/zero-trust-access`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $50.34 | $1,531.15 | $18,373.75 |
| Including example usage | $50.79 | $1,544.98 | $18,539.71 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_public_ip.firewall`](../../terraform/zero-trust-access.tf) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_firewall_policy.main`](../../terraform/zero-trust-access.tf) | Global | Capacity · Policy analytics Deployment (1 Hour) · 730 × $0.34246 | $8.22 | $250.00 | $2,999.95 |
| [`azurerm_firewall.main`](../../terraform/zero-trust-access.tf) | eastus2 | Capacity · Premium Deployment (1 Hour) · 730 × $1.75 | $42.00 | $1,277.50 | $15,330.00 |
| [`azurerm_key_vault.main`](../../terraform/zero-trust-access.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_public_ip.firewall` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_firewall_policy.main` — Policy Analytics enabled for 730 hours per policy, independent of the number of attached firewalls.
- `azurerm_firewall.main` — Assume 730 total provisioned hours. Premium Azure Firewall deployment in a virtual network. Fixed fee only.
- `azurerm_key_vault.main` — Example. 10,000 secret operations per vault per month.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $50.34 | $1,531.15 | $18,373.84 |
| M (1×) | $50.79 | $1,544.98 | $18,539.71 |
| L (4×) | $53.52 | $1,627.87 | $19,534.39 |
| XL (10×) | $58.97 | $1,793.65 | $21,523.75 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check table-specific included retention and add chargeable retained GB-months. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_public_ip.firewall`](../../terraform/zero-trust-access.tf)
- Confirm enabled hours, attached firewalls and policy regions. Check any separate policy fee and replace example log volume with measured ingestion. [`azurerm_firewall_policy.main`](../../terraform/zero-trust-access.tf)
- Add processed GB, applicable capacity-unit hours, security add-ons and bandwidth. [`azurerm_firewall.main`](../../terraform/zero-trust-access.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.main`](../../terraform/zero-trust-access.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
