# Cost estimate for `web/multi-region-web-app`

**Partial · Capacity + examples · Global, eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.26 | $159.91 | $1,918.89 |
| Including example usage | $5.64 | $171.47 | $2,057.61 |

The subtotal covers only the priced items. Unresolved costs are excluded.

2026-12-13 · Starter · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus, westus2. The headline identifies only priced regions for partial estimates.

[Example variables](../../terraform/terraform.tfvars.example) supplied missing required values. Explicit Terraform defaults take precedence.

## Priced items

Each amount is part of the same monthly estimate. The daily and yearly amounts use the unrounded monthly value. Capacity assumes continuous allocation unless stated otherwise.

| Terraform resource | Pricing region or zone | Meter and quantity | Day | Month | Year |
|---|---|---|---:|---:|---:|
| [`azurerm_service_plan.regional["primary"]`](../../terraform/app-service.tf) | eastus | Capacity · S1 App (1 Hour) · 730 × $0.095 | $2.28 | $69.35 | $832.20 |
| [`azurerm_service_plan.regional["secondary"]`](../../terraform/app-service.tf) | westus2 | Capacity · S1 App (1 Hour) · 730 × $0.08 | $1.92 | $58.40 | $700.80 |
| [`azurerm_key_vault.regional["primary"]`](../../terraform/key-vault.tf) | eastus | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_key_vault.regional["secondary"]`](../../terraform/key-vault.tf) | westus2 | Example · Operations (10K) · 1 × $0.03 | $0.000986 | $0.03 | $0.36 |
| [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf) | eastus | Example · Analytics Logs Data Ingestion (1 GB) · 5 × $0.0 + 5 × $2.3 | $0.38 | $11.50 | $138.00 |
| [`azurerm_mssql_database.regional["primary"]`](../../terraform/sql-database.tf) | eastus | Capacity · S0 DTUs (1/Day) · 30.416667 × $0.4839 | $0.48 | $14.72 | $176.62 |
| [`azurerm_mssql_database.regional["secondary"]`](../../terraform/sql-database.tf) | westus2 | Capacity · S0 DTUs (1/Day) · 30.416667 × $0.4839 | $0.48 | $14.72 | $176.62 |
| [`azurerm_traffic_manager_profile.main`](../../terraform/traffic-manager.tf) | Global | Capacity · Azure Endpoint Health Checks (1) · 2 × $0.36 | $0.02 | $0.72 | $8.64 |
| [`azurerm_traffic_manager_profile.main`](../../terraform/traffic-manager.tf) | Global | Capacity · Azure Endpoint HTTPS Health Check Add-On (1) · 2 × $1.0 | $0.07 | $2.00 | $24.00 |

## Quantity assumptions

- `azurerm_service_plan.regional["primary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_service_plan.regional["secondary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_key_vault.regional["primary"]` — Example. 10,000 secret operations per vault per month.
- `azurerm_key_vault.regional["secondary"]` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_mssql_database.regional["primary"]` — S0 standalone database billed in database-days.
- `azurerm_mssql_database.regional["secondary"]` — S0 standalone database billed in database-days.
- `azurerm_traffic_manager_profile.main` — 2 monitored Azure endpoints with 30-second probes. Basic monitoring for one month.
- `azurerm_traffic_manager_profile.main` — 2 monitored Azure endpoints with 30-second probes. HTTPS surcharge for one month.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## How to complete this estimate

In a private copy of the [inventory](inventory.csv), replace the monthly examples with measured values. Use the original import units and update the notes with your source and time window.

- `Mgmt_LogAnalytics` — `IngestedGB`
- `Security_KeyVault` — `SecretOperations`

### Usage scenarios

The sizes change only those examples. Provisioned capacity stays fixed. Each row is a separate partial estimate. A zero can result from an allowance. Missing charges remain unknown.

| Usage size | Average day | Average month | Year |
|---|---:|---:|---:|
| S (0.25×) | $5.26 | $159.92 | $1,919.07 |
| M (1×) | $5.64 | $171.47 | $2,057.61 |
| L (4×) | $7.91 | $240.65 | $2,887.77 |
| XL (10×) | $12.46 | $379.01 | $4,548.09 |

Use the [sizing and traffic guide](../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.regional["primary"]`](../../terraform/app-service.tf), [`azurerm_service_plan.regional["secondary"]`](../../terraform/app-service.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.regional["primary"]`](../../terraform/key-vault.tf), [`azurerm_key_vault.regional["secondary"]`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.regional["primary"]`](../../terraform/sql-database.tf), [`azurerm_mssql_database.regional["secondary"]`](../../terraform/sql-database.tf)
- Measure Traffic Manager DNS queries and check endpoint eligibility and monitoring status. [`azurerm_traffic_manager_profile.main`](../../terraform/traffic-manager.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
