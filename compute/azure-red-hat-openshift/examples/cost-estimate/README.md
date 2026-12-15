# Cost estimate for `compute/azure-red-hat-openshift`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $53.59 | $1,630.08 | $19,560.96 |
| Including example usage | $54.05 | $1,643.88 | $19,726.56 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Confirm the managed tier of all three 128 GiB worker disks. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf) | eastus2 | Capacity · D8s v3 (1 Hour) · 2,190 × $0.384 | $27.65 | $840.96 | $10,091.52 |
| [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf) | eastus2 | Capacity · D4s v3 (1 Hour) · 2,190 × $0.192 | $13.82 | $420.48 | $5,045.76 |
| [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf) | eastus2 | Capacity · P30 LRS Disk (1/Month) · 3 × $122.88 | $12.12 | $368.64 | $4,423.68 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_redhat_openshift_cluster.main` — 2,190 Linux VM hours. Three OpenShift control nodes per cluster.
- `azurerm_redhat_openshift_cluster.main` — 2,190 Linux VM hours. Configured OpenShift workers.
- `azurerm_redhat_openshift_cluster.main` — One 1,024 GiB Premium SSD LRS disk per OpenShift control node.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The estimate includes three control nodes with a 1,024 GiB P30 disk each and three worker VMs. OpenShift licenses for three four-core workers at $0.171 per hour for 730 hours add $374.49. The resulting $2,018.37 monthly example still excludes the three 128 GiB worker disks, application volumes, ingress and scaling. Confirm the worker disk tier before adding those charges.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $53.59 | $1,630.08 | $19,560.96 |
| M (1×) | $54.05 | $1,643.88 | $19,726.56 |
| L (4×) | $56.77 | $1,726.68 | $20,720.16 |
| XL (10×) | $62.21 | $1,892.28 | $22,707.36 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add OpenShift worker licenses, worker disks, application volumes and networking. Check ingress and actual worker hours after scaling. [`azurerm_redhat_openshift_cluster.main`](../../terraform/azure-red-hat-openshift.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
