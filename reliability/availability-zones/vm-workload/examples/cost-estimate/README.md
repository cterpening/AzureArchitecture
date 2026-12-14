# Cost estimate for `reliability/availability-zones/vm-workload`

**Partial · Capacity + examples · eastus2 (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $30.80 | $936.82 | $11,241.84 |
| Including example usage | $31.25 | $950.62 | $11,407.44 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [../profile.example.json](../../profile.example.json) [tests/workload.tftest.hcl](../../terraform/tests/workload.tftest.hcl)

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_log_analytics_workspace.workload`](../../terraform/main.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |
| [`azurerm_resource_group_template_deployment.tiers.arm.front`](../../tiers.json) | eastus2 | Capacity · D2s v5 (1 Hour) · 2,190 × $0.096 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_resource_group_template_deployment.tiers.arm.front.dataDisk`](../../tiers.json) | eastus2 | Capacity · P4 LRS Disk (1/Month) · 3 × $4.8001 | $0.47 | $14.40 | $172.80 |
| [`azurerm_resource_group_template_deployment.tiers.arm.api`](../../tiers.json) | eastus2 | Capacity · D2s v5 (1 Hour) · 2,190 × $0.096 | $6.91 | $210.24 | $2,522.88 |
| [`azurerm_resource_group_template_deployment.tiers.arm.api.dataDisk`](../../tiers.json) | eastus2 | Capacity · P4 ZRS Disk (1/Month) · 3 × $7.2 | $0.71 | $21.60 | $259.20 |
| [`azurerm_resource_group_template_deployment.tiers.arm.gateway-ip`](../../tiers.json) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_resource_group_template_deployment.tiers.arm.egress-ip`](../../tiers.json) | eastus2 | Capacity · Standard IPv4 Static Public IP (1 Hour) · 730 × $0.005 | $0.12 | $3.65 | $43.80 |
| [`azurerm_resource_group_template_deployment.tiers.arm.gateway`](../../tiers.json) | eastus2 | Capacity · Standard Fixed Cost (1/Hour) · 730 × $0.36 | $8.64 | $262.80 | $3,153.60 |
| [`azurerm_resource_group_template_deployment.tiers.arm.gateway`](../../tiers.json) | eastus2 | Capacity · Standard Capacity Units (1/Hour) · 14,600 × $0.0144 | $6.91 | $210.24 | $2,522.88 |

## Quantity assumptions

- `azurerm_log_analytics_workspace.workload` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_resource_group_template_deployment.tiers.arm.front` — Linux compute for 2,190 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_resource_group_template_deployment.tiers.arm.front.dataDisk` — Monthly managed disk count of 3 on the 32 GiB P4 LRS tier.
- `azurerm_resource_group_template_deployment.tiers.arm.api` — Linux compute for 2,190 total instance-hours. PAYG compute only. Image and application licenses are excluded.
- `azurerm_resource_group_template_deployment.tiers.arm.api.dataDisk` — Monthly managed disk count of 3 on the 32 GiB P4 ZRS tier.
- `azurerm_resource_group_template_deployment.tiers.arm.gateway-ip` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_resource_group_template_deployment.tiers.arm.egress-ip` — Assume 730 total provisioned hours. Assume regional Standard static IPv4 where version or tier is omitted.
- `azurerm_resource_group_template_deployment.tiers.arm.gateway` — Assume 730 total provisioned hours. WAF v2 fixed fee at the regular rate without discounts.
- `azurerm_resource_group_template_deployment.tiers.arm.gateway` — Gateway count × reserved instances × capacity units per instance × hours = 1 × 2 × 10 × 730 = 14,600 capacity-unit hours.

[Bulk import](inventory.csv) · [Retail rates](../../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Compare the linked profile with observed VM hours for both scale sets. Verify the WAF gateway and one Premium ZRS journal disk per API instance. Add internal load balancer hours and processed GB. Replace the illustrative log quantity with measured GB.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $30.80 | $936.82 | $11,241.84 |
| M (1×) | $31.25 | $950.62 | $11,407.44 |
| L (4×) | $33.98 | $1,033.42 | $12,401.04 |
| XL (10×) | $39.42 | $1,199.02 | $14,388.24 |

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm gallery image licensing, OS disk sizes, snapshots and backups. Replace the initial VM count with actual scale history. [`azurerm_resource_group_template_deployment.tiers`](../../tiers.json)
- Add NAT gateway and internal load balancer charges, processed traffic and any extra WAF capacity. Review remaining ARM resources separately. [`azurerm_resource_group_template_deployment.tiers`](../../tiers.json)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.workload`](../../terraform/main.tf)
- Check for missing disk, snapshot, backup, network transfer and IP charges. [`azurerm_resource_group_template_deployment.tiers.arm.front`](../../tiers.json), [`azurerm_resource_group_template_deployment.tiers.arm.api`](../../tiers.json)
- Check the image offer and add any Linux distribution or marketplace software fees. [`azurerm_resource_group_template_deployment.tiers.arm.front`](../../tiers.json), [`azurerm_resource_group_template_deployment.tiers.arm.api`](../../tiers.json)
- Replace configured scale set capacity with observed instance-hours after scaling. [`azurerm_resource_group_template_deployment.tiers.arm.front`](../../tiers.json), [`azurerm_resource_group_template_deployment.tiers.arm.api`](../../tiers.json)
- Check transactions, burst fees, disk sharing, snapshots and backup separately. [`azurerm_resource_group_template_deployment.tiers.arm.front.dataDisk`](../../tiers.json), [`azurerm_resource_group_template_deployment.tiers.arm.api.dataDisk`](../../tiers.json)
- Check bandwidth, DDoS protection and any service-specific address allowances. [`azurerm_resource_group_template_deployment.tiers.arm.gateway-ip`](../../tiers.json), [`azurerm_resource_group_template_deployment.tiers.arm.egress-ip`](../../tiers.json)
- Add hourly capacity above the reserved minimum, CAPTCHA sessions and bandwidth. [`azurerm_resource_group_template_deployment.tiers.arm.gateway`](../../tiers.json)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
