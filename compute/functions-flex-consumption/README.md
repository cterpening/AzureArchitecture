# Azure Functions Flex Consumption Plan

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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

The [image classification worker](examples/content-processing/README.md) processes product uploads with Azure Content Understanding and indexes their categories, captions and tags in Cosmos DB.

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
cd compute/functions-flex-consumption/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

The [Terraform entry](terraform/main.tf) accepts the [example inputs](terraform/terraform.tfvars.example). The [Bicep entry](bicep/main.bicep) targets an existing resource group. The optional [measurement parameters](bicep/sci-example.bicepparam) enable a separate ADLS account. [Architecture diagram](ARCHITECTURE.md)

## Customisation
- Add VNet integration for private outbound access
- Deploy function code via OneDeploy after provisioning the Flex host
- Add private endpoints on Storage for network isolation

## Runtime and migration

Both implementations provision a Linux FC1 host for .NET 11 isolated, a private deployment container and a system-assigned identity with Storage Blob Data Owner on the host storage account. The 2,048 MB workers scale from zero to 100 instances. Additional bindings may need additional data-plane permissions. Set `enable_monitoring = false` in Terraform or `enableMonitoring=false` in Bicep to omit telemetry. Publish a compatible Linux package with OneDeploy after the role propagates.

AzureRM 4 requires a subscription ID such as `ARM_SUBSCRIPTION_ID`. If the previous conventional Function resource already exists, create the replacement in separate Terraform state with different workload/environment names, or use a separate resource group and unique names with Bicep. Keep the previous host running until its triggers, identities, configuration and published package have been verified on Flex. Switch clients or triggers once, monitor processing and retire the original host explicitly. A normal apply against the old state can delete the existing app. [Flex migration guide](https://learn.microsoft.com/en-us/azure/azure-functions/migration/migrate-plan-consumption-to-flex)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-serverfarm 2.1.0](https://registry.terraform.io/modules/Azure/avm-res-web-serverfarm/azurerm/2.1.0), [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py compute/functions-flex-consumption/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Measurement storage role assignments use the container ARM IDs. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.46 | $14.03 | $168.41 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
