# Cost estimate for `compute/azure-spring-apps-v2`

**Partial · Logs or secrets only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Logs or secrets only | $0.45 | $13.83 | $165.96 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_key_vault.kv`](../../terraform/azure-spring-apps-v2.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_key_vault.kv` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

The S0 Java deployment requests two replicas at 0.5 vCPU and 1 GiB each. Multiply by running hours, apply included service capacity once, then add excess compute, memory and traffic or size those replicas on the migration target.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $0.000247 | $0.01 | $0.09 |
| M (1×) | $0.45 | $13.83 | $165.96 |
| L (4×) | $3.18 | $96.72 | $1,160.64 |
| XL (10×) | $8.63 | $262.50 | $3,150.00 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Compare total app resource-hours with the service plan's included capacity or size a supported replacement from the same demand. [`azurerm_spring_cloud_service.spring`](../../terraform/azure-spring-apps-v2.tf)
- List running deployments per app and consolidate replica usage under the shared Spring service plan. [`azurerm_spring_cloud_app.api`](../../terraform/azure-spring-apps-v2.tf)
- Multiply running replica-hours by requested vCPU and GiB per replica to size compute and memory usage. [`azurerm_spring_cloud_java_deployment.api_deployment`](../../terraform/azure-spring-apps-v2.tf)
- Use deployment history to count overlapping rollout hours without duplicating the active deployment's replicas. [`azurerm_spring_cloud_active_deployment.api_active`](../../terraform/azure-spring-apps-v2.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.kv`](../../terraform/azure-spring-apps-v2.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
