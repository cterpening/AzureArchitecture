# Cost estimate for `web/multi-region-web-app`

**Partial · Capacity + examples · eastus, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.17 | $157.19 | $1,886.25 |
| Including example usage | $5.55 | $168.75 | $2,024.97 |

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

## Quantity assumptions

- `azurerm_service_plan.regional["primary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_service_plan.regional["secondary"]` — Plan count × assumed workers per plan × hours = 1 × 1 × 730. Apps share capacity.
- `azurerm_key_vault.regional["primary"]` — Example. 10,000 secret operations per vault per month.
- `azurerm_key_vault.regional["secondary"]` — Example. 10,000 secret operations per vault per month.
- `azurerm_log_analytics_workspace.main` — Example. 10 GB per month across the listed workspace resources, counting linked telemetry once. Assumes the full 5 GB allowance remains.
- `azurerm_mssql_database.regional["primary"]` — S0 standalone database billed in database-days.
- `azurerm_mssql_database.regional["secondary"]` — S0 standalone database billed in database-days.

[Bulk import](inventory.csv) · [Retail rates](../../../../catalog/cost-rates.csv) · [Reproduction instructions](../../../../scripts/cost-estimates/README.md)

## What to confirm

- Verify actual worker-hours and add applicable network transfer and storage. [`azurerm_service_plan.regional["primary"]`](../../terraform/app-service.tf), [`azurerm_service_plan.regional["secondary"]`](../../terraform/app-service.tf)
- Measure key and secret operations by class, HSM key versions, renewals and rotations. [`azurerm_key_vault.regional["primary"]`](../../terraform/key-vault.tf), [`azurerm_key_vault.regional["secondary"]`](../../terraform/key-vault.tf)
- Replace the example with combined monthly billable Analytics Logs GB and check the remaining billing account allowance. [`azurerm_log_analytics_workspace.main`](../../terraform/monitoring.tf)
- Verify DTU tier, extra storage, replicas and backup retention. [`azurerm_mssql_database.regional["primary"]`](../../terraform/sql-database.tf), [`azurerm_mssql_database.regional["secondary"]`](../../terraform/sql-database.tf)
- Check DNS queries, monitored endpoints and health checks. [`azurerm_traffic_manager_profile.main`](../../terraform/traffic-manager.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.

See the [measurement guide](../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
