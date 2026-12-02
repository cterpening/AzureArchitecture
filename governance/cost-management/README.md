# Azure Cost Management + Budgets

## Summary
Azure Cost Management budget scoped to a resource group with 80% Forecasted and 100% Actual threshold alerts via email notification.

For a proposed pattern change, use the [saved-plan cost review](examples/change-review/README.md)
to check the affected resources and estimated monthly change before deployment.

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
cd governance/cost-management
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add `contact_roles` for Owner/Contributor notifications without hardcoded emails
- Change `time_grain` to `Quarterly` or `Annually` for longer windows
- Scope budgets at subscription or management group level for broader coverage
