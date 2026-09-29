# Azure Functions Flex Consumption Plan

## Summary
Azure Functions on the Flex Consumption plan (FC1) — the next-generation serverless plan that combines consumption-model billing with VNet integration, fast cold starts, and predictable scaling behaviour.

## Source
[Azure Functions Flex Consumption plan](https://learn.microsoft.com/en-us/azure/azure-functions/flex-consumption-plan)

## Category
compute

## Status
✅ implemented

## Architecture Overview
A Flex Consumption Function App is provisioned on a Linux FC1 plan. Application Insights (workspace-based) provides telemetry. Storage Account provides the deployment and trigger backend. System-assigned managed identity enables downstream RBAC access.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_service_plan` (FC1) | Flex Consumption plan |
| `azurerm_linux_function_app` | Linux Function App |
| `azurerm_application_insights` | Workspace-based telemetry |
| `azurerm_storage_account` | Function deployment/trigger storage |
| `azurerm_log_analytics_workspace` | Log Analytics backend |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep

## Usage
```bash
cd compute/functions-flex-consumption
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add VNet integration for private outbound access
- Deploy function code via CI/CD pipeline using the zip deploy endpoint
- Add private endpoints on Storage for network isolation
