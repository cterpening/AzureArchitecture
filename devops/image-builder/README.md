# Azure Image Builder

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary
Azure Image Builder (AIB) updates Ubuntu 22.04 LTS packages and publishes the result as a version in an Azure Compute Gallery.

## Source
[Azure Image Builder overview](https://learn.microsoft.com/en-us/azure/virtual-machines/image-builder-overview)

## Category
devops

## Status
✅ implemented

## Architecture Overview
A user-assigned identity publishes the image. Terraform retains the existing resource-group Contributor assignment. Bicep grants a custom role scoped to the distribution resource group for managed-image staging and gallery version publication. The Bicep deployer needs permission to create the custom role and assign it to the builder identity. Allow time for RBAC propagation before running a build. [Microsoft’s Image Builder permissions](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/image-builder-permissions-powershell#allow-vm-image-builder-to-distribute-images)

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

## Choose an image generation

All four variants default to Gen1 and keep the existing `ubuntu-22-04-lts` image definition and its published versions. The matching Ubuntu source is `Canonical:ubuntu-22_04-lts:server-gen1:latest`. For Gen2, set Terraform `image_generation = "V2"` or Bicep `imageGeneration = 'V2'`. This adds `ubuntu-22-04-lts-gen2` alongside the original definition and builds from `Canonical:ubuntu-22_04-lts:server:latest`. [Canonical’s Ubuntu image list](https://documentation.ubuntu.com/azure/azure-how-to/instances/find-ubuntu-images/#ubuntu-22-04-lts-jammy-jellyfish)

When upgrading an existing installation, inspect the gallery definition’s Hyper-V generation and review the source and destination in the image-template plan. Azure treats image-definition generation as immutable. The Gen2 option gives builds a separate destination and leaves existing Gen1 versions in place. Once Gen2 versions are in use, keep their managed definition when changing build configuration. Switching Terraform back to V1 plans removal of its Gen2 definition. If Azure rejects an update of an existing image template, recreate the template separately while preserving the gallery and definitions. [Gallery image version compatibility](https://learn.microsoft.com/en-us/azure/virtual-machines/troubleshooting-shared-images)

## Audit or enforce approved VM images

The optional VM image policy restricts standalone VMs in this starter’s resource group to selected versions of the active generation’s Compute Gallery image. The custom policy definition lives at subscription scope. Its single assignment lives on the resource group. The deploying identity needs permission to create the definition and assignment at those scopes. [Manage virtual machine compliance](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/security/virtual-machine-compliance)

Build, validate and publish a gallery image before approving its release number. List versions in the selected definition with `az sig image-version list --resource-group <group> --gallery-name <gallery> --gallery-image-definition <definition> --query "[].name"`. Switching to Gen2 moves the allowlist to versions in the new definition. Use Audit while publishing and validating the new versions and checking existing consumers.

All four implementations leave the policy off with an empty list. Add a version to start auditing. The Terraform and Bicep examples below approve version `1.2.3` and use the default `Audit` effect.

```hcl
approved_image_versions = [{ major = 1, minor = 2, patch = 3 }]
```

```bicep
param approvedImageVersions = [{ major: 1, minor: 2, patch: 3 }]
```

Review the group’s Azure Policy compliance results. When workloads are ready, set `vm_image_policy_effect = "Deny"` in Terraform or `param vmImagePolicyEffect = 'Deny'` in Bicep. The rule checks the VM’s image resource ID against exact approved version IDs and requires the OS disk creation option `FromImage`. Marketplace images, floating gallery references such as `latest`, other galleries, and attached OS disk creation all fail the check. During a rollout, include both approved release numbers until the previous version can retire.

Audit can flag existing VMs. Deny can block subsequent creates or updates to noncompliant VMs. Existing machines need a separate replacement plan. VM scale sets, post-deployment guest configuration, disk contents and patch verification are outside this policy’s scope. The example checks the declared VM request and trusts the releases approved by the gallery owner.

To stop enforcement, redeploy the same list with the audit effect. Terraform plans removal of the assignment and definition when the list becomes empty. An incremental Bicep deployment retains previously created resources when their condition turns false. To retire that pilot, remove the `approved-vm-images` assignment from this resource group and then delete its unreferenced custom definition. Keep Image Builder’s staging VMs in their separate staging resource group so they can still use the Marketplace source image.

From this starter directory, run the offline checks:

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
```

The six native and AVM Bicep snapshots check both image generations, the scoped publisher role, and audit and deny against approved, unapproved, Marketplace and attached-disk requests. Azure policy propagation and enforcement on submitted VM requests require a target subscription.

## Terraform diagnostics

Image Builder uses Microsoft.VirtualMachineImages/imageTemplates through an ARM deployment. The Azure Monitor index lists no resource log category for image templates. Inspect the build output in the Image Builder staging resource group. Terraform omits the previously invalid resource-level diagnostic setting. If an earlier configuration already managed `azurerm_monitor_diagnostic_setting.main[0]`, inspect the plan before updating. Removing that resource from configuration plans deletion of its managed diagnostic setting. [Azure Monitor resource log index](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/logs-index)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The four mock plans run locally. The workload uses [avm-res-virtualmachineimages-imagetemplate 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-virtualmachineimages-imagetemplate/azurerm/0.2.0). The published module owns the image template. The incremental ARM deployment preserves its original deployment ID. After initialization, run `python scripts/avm_terraform_plans.py devops/image-builder/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py devops/image-builder/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/virtual-machine-images/image-template 0.6.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/virtual-machine-images/image-template/0.6.1/avm/res/virtual-machine-images/image-template). The build VM keeps its default Standard_D2ds_v4 size and the source OS disk size. The existing workload and environment provide the template name and stable suffix.

## AVM compatibility

**Bicep.** The published orphaned AVM uses the existing workload and environment as the template name prefix and stable suffix. The Gen2 source retains its default D2ds_v4 builder SKU and source OS-disk size. source image, customization and gallery distribution are preserved. [Source 1](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/image-builder-json)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
