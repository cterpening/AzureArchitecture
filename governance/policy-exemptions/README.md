# Azure Policy Exemptions

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Policy assignment with a time-limited exemption demonstrating the Waiver and Mitigation exemption categories. Uses the built-in disk encryption audit policy applied at resource group scope.

## Source
[Azure Policy exemptions overview](https://learn.microsoft.com/en-us/azure/governance/policy/concepts/exemption-structure)

## Category
governance

## Status
✅ implemented

## Architecture Overview
A policy assignment is created at resource group scope using the built-in `Audit VMs without disk encryption` policy definition. A Waiver exemption with an expiry date is then created to exclude the resource group from enforcement during a migration window.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_resource_group_policy_assignment` | Policy assignment at RG scope |
| `azurerm_resource_group_policy_exemption` | Waiver exemption with expiry |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- `Resource Policy Contributor` or `Owner` role on the target resource group

## Usage
```bash
cd governance/policy-exemptions/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Change `exemption_category` to `Mitigation` for risk-acceptance scenarios
- Set a shorter `exemption_expiry_date` for compliance window management
- Replace the built-in policy definition with a custom initiative ID

## Terraform diagnostics

The policy assignment and exemption have no resource-scoped log category in the Azure Monitor index. The optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-ptn-policyassignment 0.2.2](https://registry.terraform.io/modules/Azure/avm-ptn-policyassignment/azurerm/0.2.2). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py governance/policy-exemptions/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/authorization/policy-assignment/sub-scope 0.1.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/authorization/policy-assignment/sub-scope/0.1.0/avm/res/authorization/policy-assignment/sub-scope).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
