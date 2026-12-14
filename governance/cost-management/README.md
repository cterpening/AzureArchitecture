# Azure Cost Management + Budgets

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

## Summary
Azure Cost Management budget scoped to a resource group with 80% Forecasted and 100% Actual threshold alerts via email notification.

## Source
[Azure Cost Management + Billing overview](https://learn.microsoft.com/en-us/azure/cost-management-billing/cost-management-billing-overview)

## Category
governance

## Status
✅ implemented

## Architecture Overview
A monthly budget is created at resource group scope. Two notifications are configured: a forecasted alert at 80% of budget (early warning) and an actual spend alert at 100% (breach notification). Both send email to the FinOps team.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_consumption_budget_resource_group` | Monthly budget with dual thresholds |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- `Cost Management Contributor` role on the resource group

## Usage
```bash
cd governance/cost-management/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `contact_roles` for Owner/Contributor notifications without hardcoded emails
- Change `time_grain` to `Quarterly` or `Annually` for longer windows
- Scope budgets at subscription or management group level for broader coverage

Terraform keeps the Log Analytics workspace in both monitoring-flag configurations. The primary resource type has no Azure Monitor resource-log or metric categories for a diagnostic setting. Review any proposed removal of the old diagnostic setting when upgrading existing state. [Azure Monitor supported resources](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## AVM compatibility

**Bicep.** The resource-group budget separates an 80 percent Forecasted notification and a 100 percent Actual notification. The RG budget 0.1.0 has one thresholdType across every threshold. All earlier published root budgets (0.1.0 through 0.3.8) use Actual only or one shared thresholdType, and the root budget targets subscription scope. [Source 1](https://github.com/Azure/bicep-registry-modules/blob/avm/res/consumption/budget/rg-scope/0.1.0/avm/res/consumption/budget/rg-scope/main.bicep) · [Source 2](https://github.com/Azure/bicep-registry-modules/blob/avm/res/consumption/budget/0.3.8/avm/res/consumption/budget/main.bicep)

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.Consumption/budgets.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
