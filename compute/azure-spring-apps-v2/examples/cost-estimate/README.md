# Cost estimate for `compute/azure-spring-apps-v2`

**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $13.92 | $423.40 | $5,080.80 |
| Including example usage | $14.37 | $437.23 | $5,246.76 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

**Deployment check.** Use for an existing eligible subscription only. Basic and Standard plans no longer accept new customers. Reprice a migration separately. [Review assumptions](../../../../scripts/cost-estimates/scope-checks.csv)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_spring_cloud_service.spring`](../../terraform/azure-spring-apps-v2.tf) | eastus2 | Capacity · Standard vCPU and Memory Group Duration (1 Hour) · 730 × $0.58 | $13.92 | $423.40 | $5,080.80 |
| [`azurerm_key_vault.kv`](../../terraform/azure-spring-apps-v2.tf) | eastus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf) | eastus2 | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.76 | $0.45 | $13.80 | $165.60 |

## Quantity assumptions

- `azurerm_spring_cloud_service.spring` — One Standard base group per running service for 730 hours. Assumes an eligible existing customer and no remaining shared monthly grant.
- `azurerm_key_vault.kv` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.law` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

Both S0 Java replicas at 0.5 vCPU and 1 GiB each fit in one Standard group of six vCPUs and 12 GB. Check other apps sharing the service before adding overage. Only existing customers are eligible. Plan migration before March 31, 2028.

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $13.92 | $423.41 | $5,080.89 |
| M (1×) | $14.37 | $437.23 | $5,246.76 |
| L (4×) | $17.10 | $520.12 | $6,241.44 |
| XL (10×) | $22.55 | $685.90 | $8,230.80 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Confirm eligible Spring service hours and remaining monthly grant. Add only compute and memory above the included group, plus network traffic. [`azurerm_spring_cloud_service.spring`](../../terraform/azure-spring-apps-v2.tf)
- List running deployments per app and consolidate replica usage under the shared Spring service plan. [`azurerm_spring_cloud_app.api`](../../terraform/azure-spring-apps-v2.tf)
- Multiply running replica-hours by requested vCPU and GiB per replica to size compute and memory usage. [`azurerm_spring_cloud_java_deployment.api_deployment`](../../terraform/azure-spring-apps-v2.tf)
- Use deployment history to count overlapping rollout hours without duplicating the active deployment's replicas. [`azurerm_spring_cloud_active_deployment.api_active`](../../terraform/azure-spring-apps-v2.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.kv`](../../terraform/azure-spring-apps-v2.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.law`](../../terraform/monitoring.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
