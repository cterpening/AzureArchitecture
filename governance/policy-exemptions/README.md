# Azure Policy Exemptions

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
cd governance/policy-exemptions
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Change `exemption_category` to `Mitigation` for risk-acceptance scenarios
- Set a shorter `exemption_expiry_date` for compliance window management
- Replace the built-in policy definition with a custom initiative ID

## Terraform diagnostics

The policy assignment and exemption have no resource-scoped log category in the Azure Monitor index. The optional workspace and identity are available for integration. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)
