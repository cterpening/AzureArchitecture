# Cost estimate for `compute/azure-container-apps-jobs`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.48 | $14.70 | $176.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_app_job.main`](../../terraform/azure-container-apps-jobs.tf) | eastus2 | Example · Standard vCPU Active Usage (1 Second) · 30,000 × $0.000024 | $0.02 | $0.72 | $8.64 |
| [`azurerm_container_app_job.main`](../../terraform/azure-container-apps-jobs.tf) | eastus2 | Example · Standard Memory Active Usage (1 GiB Second) · 60,000 × $0.000003 | $0.01 | $0.18 | $2.16 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_container_app_job.main` — Example per job uses 1,000 successful 60-second runs per month on Consumption with no retries. Shared grants assumed exhausted. CPU per run is 0.5 vCPU.
- `azurerm_container_app_job.main` — Example per job uses 1,000 successful 60-second runs per month on Consumption with no retries. Shared grants assumed exhausted. Memory per run is 1 GiB.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Each manual job replica requests 0.5 vCPU and 1 GiB. Sum actual replica seconds across runs and retries, then multiply by each request for vCPU-seconds and GiB-seconds. The 600-second timeout is an upper bound per attempt.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Starter_JobCPU` — `Quantity`
- `Starter_JobMemory` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.01 | $0.23 | $2.70 |
| M (1×) | $0.48 | $14.70 | $176.40 |
| L (4×) | $3.29 | $100.20 | $1,202.40 |
| XL (10×) | $8.92 | $271.20 | $3,254.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check Container Apps plan, active and idle CPU and memory, requests and environment. [`azurerm_container_app_environment.main`](../../terraform/azure-container-apps-jobs.tf)
- Check the hosting plan and subscription grants. Sum active replica-seconds including retries and startup. Multiply by allocated vCPU and GiB separately. [`azurerm_container_app_job.main`](../../terraform/azure-container-apps-jobs.tf)
- Add image pulls, logs, environment charges and any third-party runtime license. [`azurerm_container_app_job.main`](../../terraform/azure-container-apps-jobs.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
