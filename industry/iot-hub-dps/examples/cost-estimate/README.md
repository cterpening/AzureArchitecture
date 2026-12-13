# Cost estimate for `industry/iot-hub-dps`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.82 | $25.00 | $300.00 |
| Including example usage | $1.31 | $39.80 | $477.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_iothub.main`](../../terraform/iot.tf) | eastus2 | Capacity · S1 Unit (1/Month) · 1 × $25.0 | $0.82 | $25.00 | $300.00 |
| [`azurerm_iothub_dps.main`](../../terraform/iot.tf) | eastus2 | Example · S1 Operations (1K) · 10 × $0.1 | $0.03 | $1.00 | $12.00 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_iothub.main` — Configured IoT Hub units for one month.
- `azurerm_iothub_dps.main` — Example. 10,000 provisioning operations per service per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Confirm daily message size, count, device twins and peak throughput against the hub quota. [`azurerm_iothub.main`](../../terraform/iot.tf)
- Count registrations, retries and reprovisioning. [`azurerm_iothub_dps.main`](../../terraform/iot.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
