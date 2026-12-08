# Azure Image Builder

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
cd devops/image-builder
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
