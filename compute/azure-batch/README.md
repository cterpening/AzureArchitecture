# Azure Batch

Pattern #193 — Large-scale parallel and HPC workloads with Azure Batch.

## Overview

Azure Batch runs large-scale parallel and high-performance computing (HPC) applications efficiently in the cloud. This pattern deploys a Batch account with associated storage.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Storage Account | `Microsoft.Storage/storageAccounts` | Job data storage |
| Batch Account | `Microsoft.Batch/batchAccounts` | Compute orchestration |

## References

- [Azure Batch overview](https://learn.microsoft.com/en-us/azure/batch/batch-technical-overview)
