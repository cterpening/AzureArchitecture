# Azure SQL Hyperscale

## Summary

This pattern deploys an enterprise Azure SQL Database running on the Hyperscale tier. Hyperscale decouples compute and storage, providing auto-scaling storage up to 100 TB+, rapid scaling up/down, near-instant point-in-time restores and database copies, zero-impact backups, and up to 4 read replicas for high-throughput read scale-out.

## Source

[Azure SQL Database Hyperscale documentation](https://learn.microsoft.com/en-us/azure/azure-sql/database/service-tier-hyperscale-frequently-asked-questions-faq)

## Category

`database`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Azure SQL Logical Server** — Managed server host configured with Azure Active Directory (Entra ID) authentication, System-Assigned Managed Identity, and TLS 1.2 minimum encryption.
- **Hyperscale Database Tier** — Highly scalable architecture utilizing tiered page servers, log service, and Geo-redundant backup storage. Storage size is unconstrained and dynamically expands (no `max_size_gb` parameter specified).
- **Read Scale-Out** — Configurable read replica instances (0 to 4) allowing offloading of reporting and read-only analytical query workloads.
- **Extended Auditing & Diagnostics** — Server-level audit streaming combined with detailed database diagnostic metrics (SQLInsights, AutomaticTuning, QueryStoreRuntimeStatistics, Errors, DatabaseWaitStatistics) routed to Log Analytics.

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Logical resource container and deployment boundary |
| `azurerm_mssql_server` | Azure SQL logical server host with Entra ID admin |
| `azurerm_mssql_server_extended_auditing_policy` | Server-wide audit event publishing to Azure Monitor |
| `azurerm_mssql_database` | Hyperscale SQL database with dynamic storage allocation |
| `azurerm_log_analytics_workspace` | Centralized log analytics workspace for diagnostics and telemetry |
| `azurerm_monitor_diagnostic_setting` | Database telemetry streaming for performance, tuning, and errors |

## Prerequisites

- Azure subscription with Contributor and User Access Administrator permissions
- Active Azure Active Directory / Entra ID tenant
- Terraform >= 1.0 (AzureRM provider ~> 3.0) or Azure CLI >= 2.45.0
- Registered resource providers: `Microsoft.Sql`, `Microsoft.OperationalInsights`, `Microsoft.Insights`

## Usage

### Terraform

```bash
cd database/sql-hyperscale
terraform init
terraform plan -var="project_name=myhypersql" -var="environment=dev"
terraform apply -var="project_name=myhypersql" -var="environment=dev"
```

### Bicep

```bash
cd database/sql-hyperscale/bicep
az group create --name rg-myhypersql-dev --location eastus
az deployment group create \
  --resource-group rg-myhypersql-dev \
  --template-file main.bicep \
  --parameters projectName=myhypersql environment=dev
```

## Customization

- **Read Scale-Out**: Set `read_replicas` (e.g., `read_replicas = 2`) to allocate secondary read-only compute replicas for reporting queries.
- **Compute Sizing**: Adjust service objective (e.g., serverless compute or provisioned vCores HS_Gen5_2, HS_Gen5_4, etc.) as workloads require.
- **High Availability**: Hyperscale supports Zone Redundancy in supported regions for resilient multi-zone failure domains.
- **Network Security**: Configure Private Endpoints and disable `public_network_access_enabled` for complete private isolation.

## Operational Considerations

- **Storage Allocation**: In Hyperscale, storage grows dynamically in 10 GB increments up to 100 TB. You do not specify or manage database file limits.
- **Fast Restore**: Point-in-time restore is nearly instantaneous (minutes rather than hours) regardless of database size because file operations are snapshot-based.
- **Query Store**: Query Store runtime statistics and wait statistics are enabled and streamed directly to Log Analytics for continuous performance tuning.

## Cost Considerations

- **Compute vs Storage Billing**: Compute (vCores) and storage (GB allocated) are billed independently in Hyperscale.
- **Read Replicas**: Each active read replica is billed at the same compute rate as the primary replica.
- **Log Service**: Billed based on transactional log generation rates.

## Security Considerations

- **Azure AD Only Authentication**: Integrated with current deploying identity as Active Directory administrator, eliminating SQL authentication vulnerabilities.
- **Transport Encryption**: Minimum TLS version is strictly enforced to 1.2.
- **Auditing**: Extended auditing policy captures database events and security anomalies to Azure Monitor.

## Known Gaps

- Firewall rules and Virtual Network Private Endpoints are not pre-configured; adjust public access policy according to your organization's security posture.
- Transparent Data Encryption (TDE) uses Service-Managed Keys; customer-managed key (CMK) via Key Vault can be layered on top.

## Next Steps

- Implement Private Endpoints and DNS zone linking for zero-trust database access.
- Configure Customer-Managed Key (CMK) encryption with Azure Key Vault.
- Establish alert rules in Azure Monitor based on DatabaseWaitStatistics and CPU capacity.
