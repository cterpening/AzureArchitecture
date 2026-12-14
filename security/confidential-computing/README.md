# Azure Confidential Computing

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Overview

Deploys an **Azure Confidential VM** using the DCsv3 series (`Standard_DC4s_v3`) with **Secure Boot**, **vTPM**, and hardware-based Trusted Execution Environment (TEE). Includes Azure Key Vault Premium for attestation key management and Log Analytics for audit logging.

## Architecture

```
Resource Group
├── Confidential VM (DCsv3, vTPM + Secure Boot, CVM image)
│   ├── User-Assigned Managed Identity
│   └── Premium OS Disk (DiskWithVMGuestState encryption)
├── Key Vault (Premium SKU, purge protection, RBAC)
├── Virtual Network → Confidential Subnet (NSG: deny all inbound)
└── Log Analytics Workspace (90-day retention)
```

## CAF Compliance

| Check | Status |
|-------|--------|
| Naming convention (vm-cc-, kv-, vnet-, log-) | ✅ |
| All 6 mandatory tags (DataClassification=Confidential) | ✅ |
| User-assigned managed identity | ✅ |
| Key Vault Premium with purge protection | ✅ |
| vTPM + Secure Boot | ✅ |
| NSG deny-all inbound | ✅ |

## Usage

### Terraform

```hcl
terraform -chdir=terraform init
terraform -chdir=terraform plan \
  -var="project_name=mycc" \
  -var="ssh_public_key=$(cat ~/.ssh/id_rsa.pub)"
terraform -chdir=terraform apply \
  -var="project_name=mycc" \
  -var="ssh_public_key=$(cat ~/.ssh/id_rsa.pub)"
```

### Bicep

```bash
az group create --name rg-mycc-dev --location eastus
az deployment group create \
  --resource-group rg-mycc-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mycc sshPublicKey="$(cat ~/.ssh/id_rsa.pub)"
```

## Variables

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `project_name` | string | — | Project name (lowercase alphanumeric, max 12) |
| `environment` | string | `dev` | dev / staging / prod |
| `location` | string | `eastus` | Azure region (DCsv3 availability: eastus, westeurope, etc.) |
| `admin_username` | string | `azureadmin` | VM admin username |
| `ssh_public_key` | string | — | SSH public key for VM access |
| `log_retention_days` | number | `90` | Log Analytics retention |

## References

- [Azure Confidential Computing overview](https://learn.microsoft.com/en-us/azure/confidential-computing/overview)
- [Confidential VMs](https://learn.microsoft.com/en-us/azure/confidential-computing/confidential-vm-overview)
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/browse/)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-compute-virtualmachine 0.22.1](https://registry.terraform.io/modules/Azure/avm-res-compute-virtualmachine/azurerm/0.22.1). The AVM owns the original workload VM and NIC. Supplied credentials, workload images and marketplace plans are retained. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The original requires ConfidentialVM, UEFI Secure Boot and vTPM, and guest-state-only encryption (DiskWithVMGuestState). The VM AVM 0.23.0 drops both UEFI switches for ConfidentialVM and does not forward the managed OS disk securityEncryptionType, as confirmed in the native comparison. All 41 published VM Bicep tags through 0.23.0 condition UEFI settings on TrustedLaunch or lack this coverage. The confidential-compute pattern in the pinned index is Terraform-only.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $9.22 | $280.32 | $3,363.84 |
| Including example usage | $9.67 | $294.15 | $3,529.80 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
