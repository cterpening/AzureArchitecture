# Cost estimate for `compute/azure-virtual-desktop/bcdr`

**Partial · Capacity + examples · centralus, eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.60 | $48.70 | $584.40 |
| Including example usage | $1.60 | $48.74 | $584.88 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include centralus, eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/infra.tftest.hcl](../../tests/infra.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_storage_share.profiles["primary"]`](../../main.tf) | eastus2 | Capacity · Premium LRS Provisioned (1 GB/Month) · 100 × $0.16 | $0.53 | $16.00 | $192.00 |
| [`azurerm_storage_share.profiles["secondary"]`](../../main.tf) | centralus | Capacity · Premium LRS Provisioned (1 GB/Month) · 100 × $0.181 | $0.60 | $18.10 | $217.20 |
| [`azurerm_private_endpoint.profiles["primary"]`](../../main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.profiles["primary"]`](../../main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.profiles["primary"]`](../../main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.profiles["secondary"]`](../../main.tf) | Global | Capacity · Standard Private Endpoint (1 Hour) · 730 × $0.01 | $0.24 | $7.30 | $87.60 |
| [`azurerm_private_endpoint.profiles["secondary"]`](../../main.tf) | Global | Example · Standard Data Processed - Ingress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |
| [`azurerm_private_endpoint.profiles["secondary"]`](../../main.tf) | Global | Example · Standard Data Processed - Egress (1 GB) · 1 × $0.01 | $0.000329 | $0.01 | $0.12 |

## Quantity assumptions

- `azurerm_storage_share.profiles["primary"]` — Premium Files LRS provisioned v1 share at its configured quota for one month.
- `azurerm_storage_share.profiles["secondary"]` — Premium Files LRS provisioned v1 share at its configured quota for one month.
- `azurerm_private_endpoint.profiles["primary"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.profiles["primary"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.
- `azurerm_private_endpoint.profiles["secondary"]` — Assume 730 total provisioned hours. Assume the Standard private endpoint hourly meter in the Global catalog.
- `azurerm_private_endpoint.profiles["secondary"]` — Example uses 1 GB per direction per private endpoint monthly, no peering.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Size active and warm standby session hosts in both regions. Verify the two 100 GiB Premium Files shares and endpoint counts. Measure cross-region FSLogix writes and recovery test hours.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Networking_VirtualNetwork` — `PrivateLinkProcessedEgressGB`, `PrivateLinkProcessedIngressGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $1.60 | $48.71 | $584.52 |
| M (1×) | $1.60 | $48.74 | $584.88 |
| L (4×) | $1.61 | $48.86 | $586.32 |
| XL (10×) | $1.61 | $49.10 | $589.20 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Add session host VM hours, user licensing and profile storage. [`azurerm_virtual_desktop_host_pool.regional["primary"]`](../../main.tf), [`azurerm_virtual_desktop_host_pool.regional["secondary"]`](../../main.tf)
- Verify provisioning model, burst usage, snapshots, cross-region writes and recovery test duration. [`azurerm_storage_share.profiles["primary"]`](../../main.tf), [`azurerm_storage_share.profiles["secondary"]`](../../main.tf)
- Verify the endpoint billing tier, processed GB in each direction and bandwidth. [`azurerm_private_endpoint.profiles["primary"]`](../../main.tf), [`azurerm_private_endpoint.profiles["secondary"]`](../../main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
