# Azure Confidential Computing (SGX VMs)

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
terraform init -backend=false
terraform validate
terraform plan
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
