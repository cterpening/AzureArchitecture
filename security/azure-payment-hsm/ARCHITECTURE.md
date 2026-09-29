# Architecture — Azure Payment HSM

## Overview

Azure Payment HSM provides Thales payShield 10K hardware security modules as a dedicated first-party Azure service. It is designed for PCI-DSS-compliant payment processing environments, enabling secure key management for PIN verification, CVV validation, EMV card issuance, and payment tokenization.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-payment-hsm-dev                             │
│                                                                 │
│  ┌───────────────────────────────────────────────────────────┐  │
│  │  VNet: 10.0.0.0/16                                        │  │
│  │                                                           │  │
│  │  ┌─────────────────────────────────────────────────────┐  │  │
│  │  │  snet-payment-hsm: 10.0.0.0/24                      │  │  │
│  │  │  Delegated: Microsoft.HardwareSecurityModules/       │  │  │
│  │  │             dedicatedHSMs                            │  │  │
│  │  │                                                      │  │  │
│  │  │  ┌─────────────────────────────────────────────┐    │  │  │
│  │  │  │  Payment HSM: phsm-payment-hsm-dev          │    │  │  │
│  │  │  │  SKU: payShield10K_LMK1_CPS60               │    │  │  │
│  │  │  │  Thales payShield 10K hardware              │    │  │  │
│  │  │  └─────────────────────────────────────────────┘    │  │  │
│  │  └─────────────────────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
         │ iSCSI / HSM API
         ▼
  Payment Application Servers (App Service / VMs)
```

## Components

### Azure Payment HSM
- Dedicated Thales payShield 10K hardware — not shared with other tenants
- FIPS 140-2 Level 3 certified HSM
- `payShield10K_LMK1_CPS60` = 60 cryptographic operations per second, LMK host authentication

### Network Delegation
- Subnet must be delegated to `Microsoft.HardwareSecurityModules/dedicatedHSMs`
- Provides exclusive network access to the physical HSM device
- No public IP — all access via VNet

## Payment Operations Supported

| Operation | Description |
|---|---|
| PIN management | PIN generation, verification, translation |
| CVV/CVC validation | Card verification value checking |
| EMV chip | Card issuance and transaction processing |
| Tokenization | Payment token generation and detokenization |
| Key management | LMK key ceremonies and transfer key wrapping |

## Security Controls

| Control | Implementation |
|---|---|
| Hardware isolation | Dedicated physical device |
| FIPS 140-2 Level 3 | Certified tamper-resistant hardware |
| Network isolation | Dedicated delegated subnet, no public IP |
| Access control | Azure RBAC + HSM host authentication |
| PCI-DSS | Meets PCI-DSS requirements for payment HSM |

## References

- [Azure Payment HSM overview](https://learn.microsoft.com/en-us/azure/payment-hsm/overview)
- [Azure Payment HSM networking](https://learn.microsoft.com/en-us/azure/payment-hsm/create-payment-hsm)
- [Thales payShield 10K](https://cpl.thalesgroup.com/encryption/hardware-security-modules/payment-hsms/payshield-10k)
