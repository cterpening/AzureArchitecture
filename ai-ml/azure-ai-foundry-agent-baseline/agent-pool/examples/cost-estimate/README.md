# Cost estimate for `ai-ml/azure-ai-foundry-agent-baseline/agent-pool`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [Fixture](../../terraform/tests/factory.tftest.hcl)

Count monthly requests, Search queries and specialist calls. Add selector tokens for ambiguous requests, Cosmos DB history writes and retention, and any extra AKS capacity.

## What to confirm

- Locate the external Cosmos account and add its throughput and storage. [`azurerm_cosmosdb_sql_database.pool`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
