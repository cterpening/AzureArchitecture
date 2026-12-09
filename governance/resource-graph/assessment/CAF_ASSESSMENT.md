# CAF assessment for Azure Resource Graph

Reviewed December 9, 2026 against the Terraform starter using AzureRM 5.16.0 and the Bicep shared query. The [migration runbook](../README.md) explains subscription selection, provider registration, state adoption and deletion behavior.

| Area | Evidence in this starter | Target-environment check |
| --- | --- | --- |
| Reliability | Terraform's named incremental ARM deployment owns one saved VM inventory query. Bicep deploys the same query directly into its target resource group. Offline plans verify the query and both monitoring states. | Confirm the deployment record and query exist at the expected IDs. Run the saved query against the intended subscriptions. |
| Security | Query results depend on the reader's Azure RBAC scope. Terraform optionally creates a user-assigned identity without granting roles. Terraform applies six CAF tags to the group, query, workspace and identity. | Confirm reader and deployment access, the selected subscription, and the workspace authentication and network settings. |
| Cost | The optional workspace uses PerGB2018 with 30-day retention. The shared-query resource has no resource-scoped log export. | Check existing workspace ingestion, retention and downstream consumers before changing the monitoring flag. |
| Operational excellence | The actual Terraform group address is `azurerm_resource_group.main`. Workspace and identity references use that group. The Terraform output identifies the ARM deployment. Bicep returns the query ID. | Verify the actual backend and workspace before changing providers. Use the subscription's Activity Log for deployment evidence under the platform's logging policy. |
| Performance efficiency | The query filters virtual machines and projects name, location, resource group and tags before ordering by name. | Check results, paging and throttling under the intended reader identity and subscription scope. |

Both new mock plans passed using Terraform 1.13.5 with AzureRM 3.117.1, 4.58.0 and 5.16.0 in isolated local configurations. Two Bicep snapshots verified the default and custom query names, regions, API and KQL. These checks used no existing Azure state or subscription. [Terraform tests](../terraform/tests/shared_query.tftest.hcl) · [Resource Graph overview](https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview)

## Revision history

The first row records the October assessment of an earlier revision. The December review checked the current resource addresses and the removal of the old policy diagnostic setting.

| Rev | Date | Author | Score | Changes |
|---|---|---|---|---|
| A | 2026-10-03 | IBM Bob | ~81% | Initial assessment. Resource Graph query deployment is well-structured; RG naming inconsistency and dangling diag target are the primary blockers. |
| B | 2026-12-09 | Repository review | Scope-based evidence above | Verified the AzureRM upgrade and replaced historical remediation advice with the current ownership and migration checks. |
