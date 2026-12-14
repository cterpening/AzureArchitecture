# Azure Management Groups

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Bicep](AVM_Bicep/).

Pattern #172 — CAF enterprise-scale management group hierarchy.

## Overview

Azure Management Groups provide governance scope above subscriptions. This pattern implements the CAF enterprise-scale hierarchy: Platform, Workloads, Sandbox, and Decommissioned management groups under the Tenant Root.

## Architecture

```
Tenant Root Group
├── mg-contoso-platform       (connectivity, identity, management)
├── mg-contoso-workloads      (production, non-production)
├── mg-contoso-sandbox        (experimentation)
└── mg-contoso-decommissioned (retiring subscriptions)
```

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Platform MG | `Microsoft.Management/managementGroups` | Platform subscriptions |
| Workloads MG | `Microsoft.Management/managementGroups` | Application workloads |
| Sandbox MG | `Microsoft.Management/managementGroups` | Developer sandboxes |
| Decommissioned MG | `Microsoft.Management/managementGroups` | Retiring subscriptions |

## Scheduled governance report

The optional Azure Governance Visualizer workflow runs weekly in a private GitHub repository. It reads the Workloads management group and its descendants and produces a Mermaid hierarchy and an HTML inventory. Both infrastructure variants provision the report identity and its scoped Reader assignment. See the [setup and offline test](examples/visualizer/README.md).

## Prerequisites

Terraform creates a diagnostic setting on each of the four management groups in this starter. AzAPI manages the settings through the management-group API. The workspace receives `Administrative` and `Policy` activity logs with `log_retention_days` days of retention (default 30). Set `enable_monitoring = false` to remove the four managed settings, workspace and supplementary identity. The deployment identity needs diagnostic setting permissions on the four child groups and access to the workspace. [Management group diagnostic settings API](https://learn.microsoft.com/en-us/rest/api/monitor/management-group-diagnostic-settings/create-or-update?view=rest-monitor-2020-01-01-preview)

- Must run with tenant-level permissions (`User Access Administrator` or `Owner` on Tenant Root)

## Usage

### Terraform

Native Terraform uses AzureRM 5.16.0 and AzAPI 2.14.0. Set `ARM_SUBSCRIPTION_ID` to the subscription that holds the reporting identity and monitoring resources. For an existing deployment, back up state, run `terraform init -upgrade`, and save a plan with the default refresh enabled so AzureRM reads the deployed credential’s parent. When the governance report is enabled, the `github-governance-report` credential must retain its existing identity ARM ID, GitHub issuer, environment subject and audience. Verify that the same identity still has Reader on Workloads and investigate any proposed replacement before applying. [Credential state upgrade](../../catalog/terraform-provider-review.md#december-11-federated-credential-migrations)

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=terraform init
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

### Bicep (tenant scope)
```bash
az deployment tenant create \
  --location eastus2 \
  --template-file bicep/main.bicep
```

## References

- [Azure Management Groups overview](https://learn.microsoft.com/en-us/azure/governance/management-groups/overview)
- [CAF enterprise-scale hierarchy](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/management-groups/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/management/management-group 0.2.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/management/management-group/0.2.0/avm/res/management/management-group).

## AVM compatibility

**Terraform.** The original four groups use runtime workload-derived names and an existing root management group. The published ALZ pattern derives its architecture and hierarchy from a preloaded static ALZ library. Its inputs do not expose the individual group names, parents or display names.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
