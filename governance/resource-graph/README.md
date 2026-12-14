# Azure Resource Graph

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #170 — Centralized resource inventory and querying using Azure Resource Graph KQL.

## Overview

Azure Resource Graph enables fast, at-scale querying of Azure resources using Kusto Query Language (KQL). This pattern stores shared queries in `Microsoft.ResourceGraph/queries` for team reuse.

## Architecture

- **Shared Query** — Saved KQL query for VM inventory
- **Resource Group** — Query storage container

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container |
| Shared Query | `Microsoft.ResourceGraph/queries` | Saved KQL |
| Optional Terraform monitoring resources | `Microsoft.ManagedIdentity/userAssignedIdentities`, `Microsoft.OperationalInsights/workspaces` | Terraform creates these by default. Set `enable_monitoring=false` to omit both. The workspace uses PerGB2018 and 30-day retention. |

## Sample Queries

```kql
// All VMs
Resources | where type =~ 'microsoft.compute/virtualmachines'
  | project name, location, resourceGroup, tags

// Resources missing required tags
Resources | where tags['Environment'] == '' or isnull(tags['Environment'])
  | project name, type, resourceGroup
```

## Usage

### Terraform

This starter pins AzureRM 5.16.0. Authenticate with your normal Azure identity and set `ARM_SUBSCRIPTION_ID` to the approved subscription before planning. A plan or apply requires a subscription. The provider can also resolve one from an explicit provider setting or Azure CLI's default account. A bare validate or mocked test works offline. [AzureRM 5.16.0 configuration](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs)

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
export ARM_SUBSCRIPTION_ID='<approved-subscription-id>'
terraform -chdir=terraform init -upgrade
terraform -chdir=terraform plan -out=reviewed.tfplan
```

After reviewing the saved plan for the approved target, use `terraform -chdir=terraform apply reviewed.tfplan`.

AzureRM 5 defaults to no automatic Azure resource-provider registration. Confirm `Microsoft.ResourceGraph` is registered on the subscription, along with `Microsoft.ManagedIdentity` and `Microsoft.OperationalInsights` when monitoring is enabled. The platform owner can register any missing namespaces or configure a specific registration list. The starter relies on the provider default and needs no general subscription registration permission once these prerequisites are met. [AzureRM v5 registration changes](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide#resource-provider-registration-changes)

#### Existing state and adoption

For an existing 3.x deployment, take a protected state backup and retain its provider lock file and prior configuration. Confirm the backend, workspace, tenant, subscription, environment, workload name and monitoring input. Preview changes with the existing provider first. In a controlled copy, follow the 4.x upgrade guide, review the refreshed plan against the existing subscription and then repeat with 5.16.0. Review each provider lock-file diff. A provider change alone does not require moving or importing these Terraform addresses. A rollback after a state-schema update may require the saved state as well as the former provider. [AzureRM v4 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/4.58.0/docs/guides/4.0-upgrade-guide) · [AzureRM v5 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/guides/5.0-upgrade-guide)

| Terraform address | Existing object to verify |
| --- | --- |
| `azurerm_resource_group.main` | `rg-resource-graph-<environment>` |
| `azurerm_resource_group_template_deployment.resource_graph_query` | The **deployment** named `resource-graph-query-deployment` in that group. Its incremental ARM template contains `query-<workload>-<environment>`. The Terraform output is the deployment ID. |
| `azurerm_user_assigned_identity.main[0]` and `azurerm_log_analytics_workspace.main[0]` | `id-resource-graph` and `log-resource-graph` when monitoring is enabled. Both names are unchanged across environments. |

For a first-time adoption, compare the actual resource IDs with these addresses and import only objects this Terraform state should own. The template deployment's import ID ends in `/providers/Microsoft.Resources/deployments/resource-graph-query-deployment`. A query created directly with Bicep has its own query ID and may have no matching Terraform deployment record. Resolve ownership before creating or replacing a deployment. The provider can delete nested template resources when destroying the deployment, including this shared query. Turning monitoring off for an existing enabled deployment also plans removal of the workspace and identity. Check workspace data retention and downstream identity grants before approving a destructive plan. [ARM deployment import and deletion behavior](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/resource_group_template_deployment)

The v5 provider renamed workspace authentication and network settings. This starter leaves those settings at their original effective defaults, which permit local authentication, internet ingestion and internet queries. Review existing private access requirements against the real plan. [Workspace schema and defaults](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/log_analytics_workspace)

For a credential-free check with Terraform 1.7 or later, run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform fmt -check`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test`. The [two mock plans](terraform/tests/shared_query.tftest.hcl) cover the complete VM inventory query, default resource names and locations, and an alternative workload and environment with monitoring disabled. A real state migration and live query execution require the target subscription.

### Bicep
```bash
az deployment group create \
  --resource-group rg-resgraph-dev \
  --template-file bicep/main.bicep
```

## References

- [Azure Resource Graph overview](https://learn.microsoft.com/en-us/azure/governance/resource-graph/overview)
- [Starter queries](https://learn.microsoft.com/en-us/azure/governance/resource-graph/samples/starter)

## Terraform diagnostics

The shared Resource Graph query has no resource-scoped log category in the Azure Monitor index. The optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

Terraform and Bicep use the documented `2024-04-01` shared-query API. The query still inventories virtual machines across the scopes visible to its reader. [Shared-query resource reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.resourcegraph/2024-04-01/queries)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-resourcegraph-query 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-resourcegraph-query/azurerm/0.2.0). The published module owns the shared query. The incremental ARM deployment preserves its original deployment ID and queryId output. After initialization, run `python scripts/avm_terraform_plans.py governance/resource-graph/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/resource-graph/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/resource-graph/query 0.3.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/resource-graph/query/0.3.2/avm/res/resource-graph/query).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
