# Cost estimate for `security/azure-sentinel-siem/incident-response`

**Blocked · No priced rows · eastus2 (test example)**

No defensible subtotal is available. Missing prices are unknown.

2026-12-13 · Companion · [Terraform source](../../terraform/) · [Comparison and assumptions](../../../../../catalog/cost-estimates.md)

Deployment locations in the source include eastus2. The headline identifies only priced regions for partial estimates.

**Test inputs used.** Confirm the region and sizing against deployment inputs. [tests/response.tftest.hcl](../../terraform/tests/response.tftest.hcl)

## How to complete this estimate

Estimate monthly incidents and retries, then count Consumption Logic App actions and Automation job minutes per incident. Add storage operations, evidence retention and incremental Sentinel ingestion.

Start with the deployment plan or the owner of the existing environment. Record the region, SKU, unit, monthly quantity and price source for each missing item. Leave unknown quantities blank.

Use the [sizing and traffic guide](../../../../../scripts/cost-estimates/SIZING.md) for measurements and examples. Use the [supplemental CSV](../../../../../scripts/cost-estimates/SUPPLEMENTAL.md) for unpriced charges or private quotes. Check existing items first so each charge appears once.

## What to confirm

- Verify the ARM resource type, service SKU and usage outside the native profiles. [`azapi_resource.runtime`](../../terraform/main.tf), [`azapi_resource.runbook`](../../terraform/main.tf), [`azapi_resource.connection`](../../terraform/main.tf), [`azapi_resource.playbook`](../../terraform/main.tf), [`azapi_resource.automation_rule`](../../terraform/main.tf)
- Verify billable outbound GB by source, destination and route. Include shared services and existing dependencies only once.
- Resolve these inputs before preparing a priced import.

See the [measurement guide](../../../../../catalog/cost-estimates.md#estimating-usage) for sizing examples and shared allowances.
