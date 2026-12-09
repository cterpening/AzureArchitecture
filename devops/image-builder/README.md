# Azure Image Builder

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Image Builder (AIB) with a Shared Image Gallery. AIB customizes Ubuntu 22.04 LTS with hardening scripts and distributes the result as a versioned shared image.

## Source
[Azure Image Builder overview](https://learn.microsoft.com/en-us/azure/virtual-machines/image-builder-overview)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A user-assigned managed identity with Contributor access builds the image template. AIB pulls the base Ubuntu 22.04 LTS Gen2 image, runs shell customisations (update + upgrade), and distributes the hardened image to a Shared Image Gallery.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_user_assigned_identity` | Image Builder identity |
| `azurerm_shared_image_gallery` | SIG for distributing versioned images |
| `azurerm_shared_image` | Image definition (Ubuntu 22.04 LTS hardened) |
| ARM template deployment | AIB template (via `azurerm_resource_group_template_deployment`) |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Register `Microsoft.VirtualMachineImages` provider in your subscription

## Usage
```bash
cd devops/image-builder/terraform
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
# After deploy: az image builder run --name <template> --resource-group <rg>
```

## Customisation
- Add more `customize` steps for your security baseline (CIS benchmarks, etc.)
- Add Windows image definitions for Windows Server 2022
- Set replication regions list for multi-region image distribution

## Terraform diagnostics

Image Builder uses Microsoft.VirtualMachineImages/imageTemplates through an ARM deployment. The Azure Monitor index lists no resource log category for image templates. Inspect the build output in the Image Builder staging resource group. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-virtualmachineimages-imagetemplate 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-virtualmachineimages-imagetemplate/azurerm/0.2.0). The published module owns the image template. The incremental ARM deployment preserves its original deployment ID. After initialization, run `python scripts/avm_terraform_plans.py devops/image-builder/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/image-builder/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/virtual-machine-images/image-template 0.6.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/virtual-machine-images/image-template/0.6.1/avm/res/virtual-machine-images/image-template). The Gen2 build VM keeps its default Standard_D2ds_v4 size and the source OS disk size. The existing workload and environment provide the template name and stable suffix.

## AVM compatibility

**Bicep.** The published orphaned AVM uses the existing workload and environment as the template name prefix and stable suffix. The Gen2 source retains its default D2ds_v4 builder SKU and source OS-disk size. source image, customization and gallery distribution are preserved. [Source 1](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/image-builder-json)
