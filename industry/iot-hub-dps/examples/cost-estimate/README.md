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

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `IoT_IoTHubDeviceProvisioningService` — `ProvisioningOperations1K`
- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.83 | $25.25 | $303.00 |
| M (1×) | $1.31 | $39.80 | $477.60 |
| L (4×) | $4.13 | $125.60 | $1,507.20 |
| XL (10×) | $9.77 | $297.20 | $3,566.40 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm daily message size, count, device twins and peak throughput against the hub quota. [`azurerm_iothub.main`](../../terraform/iot.tf)
- Count registrations, retries and reprovisioning. [`azurerm_iothub_dps.main`](../../terraform/iot.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
