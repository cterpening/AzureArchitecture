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

The [Software Carbon Intensity example](examples/carbon-intensity/README.md) adds an optional ADLS Gen2 measurement lake and a .NET 11 scoring function. The generic host works without the example. Both infrastructure formats expose the storage option, and the worker is published separately.

| Resource | Description |
|---|---|
| `azurerm_service_plan` (FC1) | Flex Consumption plan |
| `azurerm_function_app_flex_consumption` | Linux Function App |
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

The [Terraform entry](main.tf) accepts the [example inputs](terraform.tfvars.example). The [Bicep entry](bicep/main.bicep) targets an existing resource group. The optional [measurement parameters](bicep/sci-example.bicepparam) enable a separate ADLS account. [Architecture diagram](ARCHITECTURE.md)

## Customisation
- Add VNet integration for private outbound access
- Deploy function code via OneDeploy after provisioning the Flex host
- Add private endpoints on Storage for network isolation

## Runtime and migration

Both implementations provision a Linux FC1 host for .NET 11 isolated, a private deployment container and a system-assigned identity with Storage Blob Data Owner on the host storage account. The 2,048 MB workers scale from zero to 100 instances. Additional bindings may need additional data-plane permissions. Set `enable_monitoring = false` in Terraform or `enableMonitoring=false` in Bicep to omit telemetry. Publish a compatible Linux package with OneDeploy after the role propagates.

AzureRM 4 requires a subscription ID such as `ARM_SUBSCRIPTION_ID`. If the previous conventional Function resource already exists, create the replacement in separate Terraform state with different workload/environment names, or use a separate resource group and unique names with Bicep. Keep the previous host running until its triggers, identities, configuration and published package have been verified on Flex. Switch clients or triggers once, monitor processing and retire the original host explicitly. A normal apply against the old state can delete the existing app. [Flex migration guide](https://learn.microsoft.com/en-us/azure/azure-functions/migration/migrate-plan-consumption-to-flex)
