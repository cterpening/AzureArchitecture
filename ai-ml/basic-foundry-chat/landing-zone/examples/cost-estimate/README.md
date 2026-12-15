# Cost estimate for `ai-ml/basic-foundry-chat/landing-zone`

**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.48 | $14.60 | $175.20 |
| Including example usage | $0.48 | $14.64 | $175.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/landing-zone.tftest.hcl](../../terraform/tests/landing-zone.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_private_endpoint.workload["sites"]`](../../terraform/main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.workload["sites"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.workload["sites"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.workload["account"]`](../../terraform/main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.workload["account"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.workload["account"]`](../../terraform/main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |

## Quantity assumptions

- `azurerm_private_endpoint.workload["sites"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.workload["sites"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_private_endpoint.workload["account"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.workload["account"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The East US test plan supplies the region for two private endpoints. If the Foundry endpoint is reused, remove both account rows and retain the sites endpoint. Measure traffic by direction and add any extra App Service workers, agent tokens and logs.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.48 | $14.61 | $175.32 |
| M (1×) | $0.48 | $14.64 | $175.68 |
| L (4×) | $0.49 | $14.76 | $177.12 |
| XL (10×) | $0.49 | $15.00 | $180.00 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.application`](../../terraform/main.tf), [`azapi_resource.version`](../../terraform/main.tf)
- Compare the app's peak load with spare Linux App Service plan capacity and count any additional worker-hours once per plan. [`azurerm_linux_web_app.chat`](../../terraform/main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.workload["sites"]`](../../terraform/main.tf), [`azurerm_private_endpoint.workload["account"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
