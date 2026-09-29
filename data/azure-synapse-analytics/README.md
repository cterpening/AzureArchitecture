# Azure Synapse Analytics

Pattern #184 — Unified analytics platform combining big data and data warehousing.

## Overview

Azure Synapse Analytics integrates data warehousing, big data exploration, and data integration. This pattern deploys a Synapse workspace with ADLS Gen2 storage.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ADLS Gen2 | `Microsoft.Storage/storageAccounts` | Data lake storage |
| Synapse Workspace | `Microsoft.Synapse/workspaces` | Analytics hub |

## References

- [Azure Synapse Analytics](https://learn.microsoft.com/en-us/azure/synapse-analytics/overview-what-is)
