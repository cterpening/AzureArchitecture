# Cost estimate for `compute/azure-container-apps-jobs/raincode-compiler`

**Partial · Example usage only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.06 | $1.80 | $21.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/job.tftest.hcl](../../terraform/tests/job.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_container_app_job.compiler`](../../terraform/job.tf) | eastus | Example · Standard vCPU Active Usage (1 Second) · 60,000 × $0.000024 | $0.05 | $1.44 | $17.28 |
| [`azurerm_container_app_job.compiler`](../../terraform/job.tf) | eastus | Example · Standard Memory Active Usage (1 GiB Second) · 120,000 × $0.000003 | $0.01 | $0.36 | $4.32 |

## Quantity assumptions

- `azurerm_container_app_job.compiler` — Example per job uses 1,000 successful 60-second runs per month on Consumption with no retries. Shared grants assumed exhausted. CPU per run is 1 vCPU.
- `azurerm_container_app_job.compiler` — Example per job uses 1,000 successful 60-second runs per month on Consumption with no retries. Shared grants assumed exhausted. Memory per run is 2 GiB.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Multiply monthly compiler runs by measured seconds at 1 vCPU and 2 GiB per replica. Use the Container Apps environment plan and confirm Raincode licensing separately.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Starter_JobCPU` — `Quantity`
- `Starter_JobMemory` — `Quantity`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.01 | $0.45 | $5.40 |
| M (1×) | $0.06 | $1.80 | $21.60 |
| L (4×) | $0.24 | $7.20 | $86.40 |
| XL (10×) | $0.59 | $18.00 | $216.00 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Check the hosting plan and subscription grants. Sum active replica-seconds including retries and startup. Multiply by allocated vCPU and GiB separately. [`azurerm_container_app_job.compiler`](../../terraform/job.tf)
- Add image pulls, logs, environment charges and any third-party runtime license. [`azurerm_container_app_job.compiler`](../../terraform/job.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
