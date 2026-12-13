# Azure Arc-enabled SQL Server

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders.

Pattern #174 — Extend Azure SQL management capabilities to on-premises SQL Server instances.

## Overview

Azure Arc-enabled SQL Server brings Azure SQL capabilities (Defender, Assessments, inventory) to SQL Server instances running anywhere. The Azure-side resources are created by IaC; the agent connects the on-premises instance.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| Log Analytics | `Microsoft.OperationalInsights/workspaces` | SQL insights |

## Register and verify a SQL Server

Follow the [on-premises SQL management pilot](management/README.md) to connect an approved Windows host, collect its SQL Server version, configure or observe the SQL extension and check the machine-specific Azure Policy result. The optional `arc_sql_host` or `arcSqlHost` input selects the registered machine.

## References

- [Azure Arc SQL Server overview](https://learn.microsoft.com/en-us/sql/sql-server/azure-arc/overview)

## AVM compatibility

**Bicep.** The original Bicep entry point does not deploy Microsoft.AzureArcData/sqlServerInstances.

**Terraform.** The reviewed registry snapshot contains no published resource module for Microsoft.AzureArcData/sqlServerInstances. The native starter can manage the SQL connected-machine extension, which registers SQL instances through discovery.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
