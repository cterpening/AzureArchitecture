# Architecture: Azure Confidential Computing

## Pattern Reference

- **Source**: [Azure Confidential Computing](https://learn.microsoft.com/en-us/azure/confidential-computing/overview)
- **Category**: Security / Confidential Computing
- **Pattern ID**: #42

## Components

| Resource | Purpose | SKU/Config |
|----------|---------|------------|
| Linux VM (DCsv3) | Confidential VM with TEE | Standard_DC4s_v3 |
| User-Assigned Managed Identity | Workload identity for Key Vault access | — |
| Key Vault | Attestation keys, secrets | Premium (HSM-backed) |
| Virtual Network | Network isolation | 10.10.0.0/16 |
| NSG | Deny-all inbound firewall | Deny 4096 |
| Log Analytics | Audit log aggregation | PerGB2018, 90 days |

## Confidential Computing Architecture

```
Hardware (AMD SEV-SNP)
  └── Secure Boot + vTPM
       └── Confidential VM (Ubuntu 22.04 CVM image)
            ├── TEE (Trusted Execution Environment)
            │    └── Encrypted memory — even Azure operators cannot read
            ├── Managed Identity → Key Vault (attestation tokens)
            └── Guest Attestation service
```

## Security Controls

| Control | Implementation |
|---------|---------------|
| **Hardware TEE** | AMD SEV-SNP encrypted VM memory |
| **vTPM** | Virtual TPM for attestation and measured boot |
| **Secure Boot** | UEFI Secure Boot prevents boot-level rootkits |
| **Disk Encryption** | `DiskWithVMGuestState` — guest state encryption |
| **Key Management** | Key Vault Premium (FIPS 140-2 Level 3 HSM) |
| **Network Isolation** | Private subnet, NSG deny-all inbound |
| **Managed Identity** | Eliminates stored credentials |

## Attestation Flow

1. VM boots with measured UEFI (Secure Boot + vTPM)
2. Boot measurements written to vTPM PCR registers
3. Application requests attestation quote from Guest Attestation extension
4. Quote sent to Microsoft Azure Attestation (MAA) service
5. MAA returns signed JWT token confirming TEE integrity
6. Application presents token to Key Vault to retrieve secrets

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | **Confidential** (elevated for CVM workloads) |

## Region Availability Note

DCsv3 VMs are not available in all regions. Confirmed available: `eastus`, `eastus2`, `westeurope`, `westus`. Check `az vm list-skus --location <region> --size DC` before deploying.
