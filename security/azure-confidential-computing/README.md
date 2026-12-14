# Azure Confidential Computing (SGX VMs)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #231 — Deploy Intel SGX-backed DCsv3-series confidential VMs on Azure with system-assigned managed identity, isolated subnet, and CAF-compliant tagging.

The [Bicep template](bicep/main.bicep) requires the secure parameter `adminPassword`. Supply it at deployment through a Key Vault parameter reference or your deployment pipeline's secret store.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_virtual_network` | Isolated VNet (10.0.0.0/16) |
| `azurerm_subnet` | Dedicated confidential subnet |
| `azurerm_network_interface` | NIC for SGX VM |
| `azurerm_linux_virtual_machine` | DCsv3-series SGX-enabled VM |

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
| Workload | confidential-computing |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Confidential |

## Notes

- VM size `Standard_DC2s_v3` provides Intel SGX enclaves
- System-assigned managed identity enables Key Vault / Attestation access

## Terraform credentials

Inject `TF_VAR_admin_password` from your secret store before planning. For an existing deployment, supply the current credential to preserve it or coordinate a rotation with its consumers.

## OS image and migration

The DCsv3 VM targets Intel SGX enclaves on Ubuntu Server 22.04 Gen2. Verify the SGX device and install the workload's DCAP/attestation and enclave runtime dependencies. Plan an image migration for an existing VM and test attestation in the target region. [Microsoft SGX VM requirements](https://learn.microsoft.com/en-us/azure/confidential-computing/virtual-machine-solutions-sgx)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-compute-virtualmachine 0.22.1](https://registry.terraform.io/modules/Azure/avm-res-compute-virtualmachine/azurerm/0.22.1). The AVM owns the original workload VM and NIC. Supplied credentials, workload images and marketplace plans are retained. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/azure-confidential-computing/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/compute/virtual-machine 0.23.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/compute/virtual-machine/0.23.0/avm/res/compute/virtual-machine). The VM module manages the original NIC under the same resource ID. If the original omits an OS disk name, the module explicitly names it <VM>-disk-os-01. The configuration keeps the Azure ARM Detach behavior for persistent OS disks and NICs. Offline comparison resolves only the synthetic administrator username in the compiled test copy.

## Controlled research export

The optional research profile provides private input and release accounts, separate researcher and reviewer access, and a worked approval using synthetic study data. [Run the controlled export](research/README.md)

A private operator profile adds Bastion, scoped Entra guest login, restricted SSH ingress and guest authentication logs. [Deploy and exercise operator access](operator-path/README.md)

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $4.61 | $140.16 | $1,681.92 |
| Including example usage | $5.06 | $153.96 | $1,847.52 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
