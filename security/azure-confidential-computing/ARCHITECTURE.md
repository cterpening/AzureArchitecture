# Architecture — Azure Confidential Computing (SGX VMs)

## Overview

Azure Confidential Computing uses hardware-based Trusted Execution Environments (TEEs) to protect data **in use**. DCsv3-series VMs include Intel Software Guard Extensions (SGX), ensuring that workloads run in encrypted memory enclaves inaccessible to the hypervisor, OS, or other tenants.

## Architecture Diagram

```
┌─────────────────────────────────────────────────┐
│  Resource Group: rg-confidential-computing-dev  │
│                                                 │
│  ┌─────────────────────────────────────────┐   │
│  │  VNet: 10.0.0.0/16                      │   │
│  │  ┌─────────────────────────────────┐    │   │
│  │  │  Subnet: snet-confidential      │    │   │
│  │  │  10.0.1.0/24                    │    │   │
│  │  │                                 │    │   │
│  │  │  ┌────────────────────────┐     │    │   │
│  │  │  │  vm-sgx-dev            │     │    │   │
│  │  │  │  Standard_DC2s_v3      │     │    │   │
│  │  │  │  Ubuntu 22.04 Gen2      │     │    │   │
│  │  │  │  [SGX Enclave]         │     │    │   │
│  │  │  │  MSI: SystemAssigned   │     │    │   │
│  │  │  └────────────────────────┘     │    │   │
│  │  └─────────────────────────────────┘    │   │
│  └─────────────────────────────────────────┘   │
└─────────────────────────────────────────────────┘
```

## Components

### DCsv3-Series VM
- Hardware-based SGX enclave support
- Encrypted EPC (Enclave Page Cache) memory
- Only attested code runs inside the enclave

### Confidential VM Image
- Ubuntu Server 22.04 Gen2 on the SGX-capable DCsv3 series
- Verify SGX device support and install the enclave runtime, SDK and attestation components required by the workload.

### Managed Identity
- System-assigned identity enables passwordless access to Azure Key Vault for enclave secrets and to Azure Attestation for remote attestation

## Security Controls

| Control | Implementation |
|---|---|
| Data-in-use encryption | Intel SGX hardware TEE |
| Network isolation | Private subnet, no public IP |
| Identity | System-assigned MSI (no stored credentials) |
| OS hardening | CVM image with measured boot |
| Tagging | DataClassification = Confidential |

## References

- [Azure Confidential Computing](https://learn.microsoft.com/en-us/azure/confidential-computing/overview)
- [DCsv3 VM series](https://learn.microsoft.com/en-us/azure/virtual-machines/dcv3-series)
- [Azure Attestation](https://learn.microsoft.com/en-us/azure/attestation/overview)
