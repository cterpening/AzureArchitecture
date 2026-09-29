# Azure Site Recovery

Pattern #175 — VM replication and failover across Azure regions using Azure Site Recovery.

## Overview

Azure Site Recovery orchestrates replication, failover, and recovery of workloads and apps. This pattern deploys primary and DR Recovery Services Vaults in separate regions.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Primary RG | `Microsoft.Resources/resourceGroups` | Primary region container |
| DR RG | `Microsoft.Resources/resourceGroups` | DR region container |
| Primary Vault | `Microsoft.RecoveryServices/vaults` | Primary ASR vault |
| DR Vault | `Microsoft.RecoveryServices/vaults` | Secondary ASR vault |

## Usage

```bash
terraform init && terraform apply
```

## References

- [Azure Site Recovery overview](https://learn.microsoft.com/en-us/azure/site-recovery/site-recovery-overview)
