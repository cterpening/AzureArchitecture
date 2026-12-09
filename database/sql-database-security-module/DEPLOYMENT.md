# SQL Database Security Module - Deployment Guide

The [Terraform module guide](README.md) covers the equivalent Terraform implementation and state adoption.

## Prerequisites

The target resource group must already exist. Choose an existing network/subnet for private connectivity and a Log Analytics workspace or storage account for the audit destinations you plan to enable. A private endpoint needs a reachable subnet and the corresponding private DNS resolution. The Bicep deployment can accept an empty audit storage ID when forwarding only to a workspace.

## Deployment

The [entry template](bicep/main.bicep) deploys one SQL server and database. The [sample parameters](bicep/parameters.example.json) select S0 and reference the SQL password through Key Vault. Replace the example resource IDs, server name, Entra admin login and object ID. The deployment identity needs permission to resolve the Key Vault deployment reference. When auditing to storage, it also needs permission to list the audit account's keys.

Run the local checks from the repository root.

```bash
python database/sql-database-security-module/bicep/tests/validate.py --bicep bicep
```

Use an existing resource group for preview or deployment. The sample creates private connectivity only when its subnet and VNet IDs refer to real resources. With private mode enabled and no subnet supplied, public SQL access is disabled and clients have no private endpoint from this template. Turning off private mode enables the SQL public endpoint and the AllowAzureServices firewall rule.

```bash
az deployment group what-if --resource-group rg-sql-prod \
  --template-file database/sql-database-security-module/bicep/main.bicep \
  --parameters @database/sql-database-security-module/bicep/parameters.example.json
```

For an authorized deployment, use `az deployment group create` with the same arguments. Storage auditing uses the supplied storage account. Audit forwarding to Azure Monitor requires an enabled diagnostics configuration and a workspace ID. The Basic tier retains short-term backups for seven days. Production can enable long-term backup retention. The Bicep compatibility parameters `enableGeoReplication` and `secondaryRegion` have no effect. This module provisions one SQL region.

After deployment, provision database users through a SQL administrator reachable over the configured network. The [operations reference](OPERATIONS.md) includes example role grants, audit queries and checks.

## Verification

### Check deployment

Replace the sample server, database and resource group names with those deployed. Read the TDE configuration and the server audit policy. If threat detection was enabled, read the server's security alert policy resource.

```sh
rg_name=rg-sql-prod
sql_server=sql-app-prod-eastus
db_name=AppDatabase
az sql db tde show --resource-group "$rg_name" --server "$sql_server" --database "$db_name"
az sql server audit-policy show --resource-group "$rg_name" --name "$sql_server"
server_id=$(az sql server show --resource-group "$rg_name" --name "$sql_server" --query id --output tsv)
az resource show --ids "$server_id/securityAlertPolicies/default" --api-version 2023-05-01-preview --query properties.state
```

For a private deployment, check the endpoint's approval and resolve the SQL fully qualified domain name from the application network. Connect to the database using an authorized identity or use the SQL password prompt. The following example uses a SQL login and the public Azure DNS suffix. [TDE CLI commands](https://learn.microsoft.com/cli/azure/sql/db/tde) · [Server auditing CLI commands](https://learn.microsoft.com/cli/azure/sql/server/audit-policy)

```sh
sqlcmd -S "$sql_server.database.windows.net" -d "$db_name" -U sqladmin -Q "SELECT @@VERSION"
```

### Check telemetry

Run a known query against the database, allow time for ingestion, then look for the resulting audit event in the workspace. The [operations reference](OPERATIONS.md) covers audit fields, database-scoped connection metrics and role checks.

## Verification scope and costs

The offline checks inspect compiled resource settings, conditions and dependencies. Verify private DNS resolution, identity access, audit delivery and backup recovery in an authorized environment. Auditing to storage requires an account ID. Azure Monitor diagnostics require a workspace ID. Managed application users require a separate SQL role grant. Zone redundancy depends on the selected SKU and region.

The database, private endpoint, retained backups, audit storage and ingested logs can incur charges. Use the Azure pricing calculator for the chosen SKU and region. For a disposable test, delete only the dedicated resource group after verification. Keep shared storage, networking and secrets outside the test group.
