# Cost estimate for `security/azure-sentinel-siem`

**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $1.60 | $48.60 | $583.20 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_automation_account.main`](../../terraform/azure-sentinel-siem.tf) | eastus2 | Example · Basic Runtime (1 Minute) · 500 × $0.0 + 500 × $0.002 | $0.03 | $1.00 | $12.00 |
| [`azurerm_log_analytics_workspace.sentinel`](../../terraform/monitoring.tf) | eastus2 | Example · Pay-as-you-go Analysis (1 GB) · 10 × $4.76 | $1.56 | $47.60 | $571.20 |

## Quantity assumptions

- `azurerm_automation_account.main` — Example. 1,000 job minutes per month per account.
- `azurerm_log_analytics_workspace.sentinel` — Example. 10 GB per month on the Sentinel analysis meter only.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Verify run durations, included minutes and any worker hosts. [`azurerm_automation_account.main`](../../terraform/azure-sentinel-siem.tf)
- Confirm classic or simplified billing and reconcile ingestion, analytics and retention. No separate Log Analytics charge is included. [`azurerm_log_analytics_workspace.sentinel`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
