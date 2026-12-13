# Pattern #101 — Azure CycleCloud HPC on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys **Azure CycleCloud** — Microsoft's HPC cluster management platform — on a Linux VM with a dedicated VNet, dual subnets (CycleCloud server + HPC compute nodes), a storage account for the CycleCloud locker (software repository), and a Contributor role assignment enabling the CycleCloud VM to provision and manage HPC node VMs autonomously.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Virtual Network | `vnet-<project>-<suffix>` | Network isolation |
| Subnet (CycleCloud) | `snet-cyclecloud` | CycleCloud server NIC |
| Subnet (HPC Nodes) | `snet-hpc-nodes` | Compute node NICs |
| Network Interface | `nic-cyclecloud-<suffix>` | CycleCloud VM NIC |
| Linux VM | `vm-cyclecloud-<suffix>` | CycleCloud 8 server |
| Storage Account | `st<project><suffix>` | CycleCloud locker |
| Storage Container | `cyclecloud-locker` | Software & config repository |
| Role Assignment | Contributor on RG | Enables CycleCloud to manage VMs |
| Diagnostic Setting | `diag-storage-<suffix>` | Storage log/metric forwarding |

## Prerequisites

- Azure subscription with **Owner** access (required to assign Contributor role to VM MSI)
- Marketplace agreement accepted for `azurecyclecloud:azure-cyclecloud:cyclecloud8-gen2`
- Resource provider `Microsoft.Compute` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

### Accept Marketplace Agreement

```bash
az vm image terms accept \
  --publisher azurecyclecloud \
  --offer azure-cyclecloud \
  --plan cyclecloud8-gen2
```

## Usage — Terraform

```hcl
module "cyclecloud_hpc" {
  source                 = "./hpc/cyclecloud-hpc/terraform"
  project_name           = "hpccluster"
  environment            = "prod"
  location               = "eastus"
  cyclecloud_vm_size     = "Standard_D4s_v3"
  ssh_public_key         = file("~/.ssh/id_rsa.pub")
  owner                  = "hpc-team"
  cost_center            = "CC-6001"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan \
  -var="project_name=hpccluster" \
  -var="ssh_public_key=$(cat ~/.ssh/id_rsa.pub)" \
  -var="owner=hpc-team" \
  -var="cost_center=CC-6001"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-hpccluster-prod --location eastus
az deployment group create \
  --resource-group rg-hpccluster-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=hpccluster sshPublicKey="$(cat ~/.ssh/id_rsa.pub)" owner=hpc-team costCenter=CC-6001
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `cyclecloud_vm_size` | string | `Standard_D4s_v3` | CycleCloud server VM size |
| `ssh_public_key` | string (sensitive) | — | SSH public key for VM admin |
| `vnet_cidr` | string | `10.0.0.0/16` | VNet address space |
| `cyclecloud_subnet_cidr` | string | `10.0.0.0/24` | CycleCloud server subnet CIDR |
| `hpc_subnet_cidr` | string | `10.0.1.0/24` | HPC compute nodes subnet CIDR |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `cyclecloud_vm_private_ip` | CycleCloud VM private IP address |
| `cyclecloud_vm_id` | CycleCloud VM resource ID |
| `storage_account_name` | CycleCloud locker storage account name |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Post-Deployment Configuration

1. **Access CycleCloud UI**: SSH tunnel to the VM (`ssh -L 8080:localhost:8080 azureadmin@<private-ip>`) then open `https://localhost:8080`
2. **Configure storage locker**: Set `st<project><suffix>` / `cyclecloud-locker` in the CycleCloud UI under Storage Accounts
3. **Create an HPC cluster**: Use built-in cluster templates (SLURM, PBS, LSF, Grid Engine) targeting `snet-hpc-nodes`
4. **Scale**: CycleCloud auto-scales compute nodes within `snet-hpc-nodes` using its Contributor MSI

## Security Notes

- **Contributor role on resource group** is required by CycleCloud to create/manage compute node VMs; scope is limited to this resource group only
- SSH password authentication disabled; key-based only
- `ssh_public_key` marked `sensitive` in Terraform — not printed in plan output
- OS disk on Premium LRS for CycleCloud server reliability

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-compute-virtualmachine 0.22.1](https://registry.terraform.io/modules/Azure/avm-res-compute-virtualmachine/azurerm/0.22.1). The AVM owns the original workload VM and NIC. Supplied credentials, workload images and marketplace plans are retained. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py hpc/cyclecloud-hpc/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/compute/virtual-machine 0.23.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/compute/virtual-machine/0.23.0/avm/res/compute/virtual-machine). The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.07 | $154.19 | $1,850.33 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
