# Cost estimate for `ai-ml/azure-ai-foundry-agent-baseline/stock-requests`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/stock.tftest.hcl](../../terraform/tests/stock.tftest.hcl)

## How to complete this estimate

Measure tokens for both intake and purchasing, then count Cosmos DB reads and writes through approval. Estimate active and idle time for one to three Container Apps replicas at 0.5 vCPU and 1 GiB each.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Locate the external Cosmos account and add its throughput and storage. [`azurerm_cosmosdb_sql_database.pilot`](../../terraform/main.tf)
- Check Container Apps plan, active and idle CPU and memory, requests and environment. [`azurerm_container_app.service["workflow"]`](../../terraform/main.tf), [`azurerm_container_app.service["stockroom"]`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
