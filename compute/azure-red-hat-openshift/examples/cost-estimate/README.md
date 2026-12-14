# Cost estimate for `compute/azure-red-hat-openshift`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $41.47 | $1,261.44 | $15,137.28 |
| Including example usage | $41.93 | $1,275.24 | $15,302.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf) | eastus2 | Capacity · D8s v3 (1 Hour) · 2,190 × $0.384 | $27.65 | $840.96 | $10,091.52 |
| [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_redhat_openshift_cluster.main` — 2,190 Linux VM hours. Three OpenShift control nodes per cluster.
- `azurerm_redhat_openshift_cluster.main` — 2,190 Linux VM hours. Configured OpenShift workers.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The VM rows include three control nodes and three workers. Add the OpenShift worker license separately. Three four-core workers at $0.171 per hour for 730 hours add $374.49. The resulting $1,649.73 monthly example still excludes disks, ingress and scaling.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $41.47 | $1,261.44 | $15,137.28 |
| M (1×) | $41.93 | $1,275.24 | $15,302.88 |
| L (4×) | $44.65 | $1,358.04 | $16,296.48 |
| XL (10×) | $50.09 | $1,523.64 | $18,283.68 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add OpenShift worker licenses, disks, networking and ingress. Check actual worker hours after scaling. [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
