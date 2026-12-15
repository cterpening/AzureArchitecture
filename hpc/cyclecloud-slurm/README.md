# Azure CycleCloud + Slurm

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #245 — Deploy HPC infrastructure: a CycleCloud scheduler VM, Premium FileStorage share for Slurm workload exchange, and isolated HPC subnet.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Parallel heat-conduction workload

A two-node Slurm job writes its results to an optional, restricted NFS volume and compares every temperature against a serial reference. [Configure storage and run the job](parallel-heat/README.md)

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | Isolated HPC VNet (10.0.0.0/16) |
| `azurerm_subnet` | HPC dedicated subnet |
| `azurerm_storage_account` | Premium FileStorage for shared Slurm data |
| `azurerm_storage_share` | `slurm-shared` file share (100 GiB) |
| `azurerm_linux_virtual_machine` | CycleCloud scheduler VM (D4s_v3) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | cyclecloud-slurm |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- CycleCloud software installed post-deployment via cloud-init or marketplace image
- Slurm job scheduler configured through CycleCloud templates (not shown)
- Compute nodes are auto-provisioned by CycleCloud on job submission
- H-series (HBv3) or N-series VMs recommended for actual HPC jobs
- Proximity placement groups improve MPI latency between compute nodes

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## Terraform monitoring upgrade

Terraform exports account transaction metrics and enables read, write and delete logs on the storage service endpoints used by this starter. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## OS image and migration

The controller VM uses Canonical Ubuntu 24.04 Gen2. Choose matching CycleCloud and Slurm package repositories for the controller and each compute image. [Microsoft Slurm support matrix](https://learn.microsoft.com/en-us/azure/cyclecloud/slurm-4-operations)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-compute-virtualmachine 0.22.1](https://registry.terraform.io/modules/Azure/avm-res-compute-virtualmachine/azurerm/0.22.1). The AVM owns the original workload VM and NIC. Supplied credentials, workload images and marketplace plans are retained. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py hpc/cyclecloud-slurm/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/compute/virtual-machine 0.23.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/compute/virtual-machine/0.23.0/avm/res/compute/virtual-machine). The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.13 | $156.16 | $1,873.92 |
| Including example usage | $5.59 | $169.96 | $2,039.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
