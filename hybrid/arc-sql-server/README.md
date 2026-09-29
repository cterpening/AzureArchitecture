# Azure Arc-enabled SQL Server

Pattern #174 — Extend Azure SQL management capabilities to on-premises SQL Server instances.

## Overview

Azure Arc-enabled SQL Server brings Azure SQL capabilities (Defender, Assessments, inventory) to SQL Server instances running anywhere. The Azure-side resources are created by IaC; the agent connects the on-premises instance.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | SQL insights |

## Post-Deploy Registration

```bash
# On the SQL Server host (Windows/Linux)
az sql server-arc create \
  --name sql-arcsql-dev \
  --resource-group rg-arcsql-dev \
  --location eastus2
```

## References

- [Azure Arc SQL Server overview](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/overview)
