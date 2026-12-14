# Azure AI Foundry

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #236 — Deploy an Azure AI Foundry Hub and Project workspace with supporting Storage, Key Vault, and Application Insights for enterprise AI development.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_storage_account` | Artifact and dataset storage |
| `azurerm_key_vault` | Secrets and model key management |
| `azurerm_application_insights` | Monitoring and telemetry |
| ARM template deployment | AI Foundry Hub + Project (kind=Hub/Project) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | ai-foundry |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- `kind = "Hub"` and `kind = "Project"` require API version 2024-01-01-preview — not available in azurerm 3.x
- ARM template deployment used for the Hub + Project workspaces
- The Hub is the organizational unit; Projects inherit connections from the Hub
- Projects can deploy models via the model catalog and build AI agents

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-machinelearningservices-workspace 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-machinelearningservices-workspace/azurerm/0.10.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py ai-ml/azure-ai-foundry/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/machine-learning-services/workspace 0.15.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/machine-learning-services/workspace/0.15.0/avm/res/machine-learning-services/workspace).

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `Transaction` through `enabled_metric`. Key Vault explicitly uses access policies. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.06 | $168.77 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
