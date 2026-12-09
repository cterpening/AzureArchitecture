# SQL Database Security Module - Deployment Guide

The [Terraform module guide](README.md) covers the equivalent Terraform implementation and state adoption.

## Prerequisites

1. **Storage Account** - For SQL audit logs
   ```bash
   az storage account create \
     --name staudit{uniqueSuffix} \
     --resource-group rg-sql-prod \
     --kind StorageV2 \
     --access-tier Hot
   ```

2. **Log Analytics Workspace** - For diagnostics
   ```bash
   az monitor log-analytics workspace create \
     --resource-group rg-sql-prod \
     --workspace-name law-sql-prod
   ```

3. **Virtual Network** (if using private endpoint)
   - Created via network-security-module
   - Data subnet with NSG allowing port 1433 from app tier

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

For an authorized deployment, use `az deployment group create` with the same arguments. Storage auditing uses the supplied storage account. Audit forwarding to Azure Monitor requires an enabled diagnostics configuration and a workspace ID. The Basic tier retains short-term backups for seven days. Production can enable long-term backup retention. Geo-replication and an additional SQL region are outside this implementation.

After deployment, provision database users through a SQL administrator reachable over the configured network. The [operations reference](OPERATIONS.md) includes example role grants, audit queries and checks.

## Verification

### Check Deployment

```bash
# Verify TDE enabled
az sql db show -g rg-sql-prod -s sql-app-prod-eastus -n AppDatabase \
  --query properties

# Verify threat detection
az sql server threat-policy show -g rg-sql-prod -s sql-app-prod-eastus

# Verify auditing
az sql server audit-policy show -g rg-sql-prod -s sql-app-prod-eastus

# Verify private endpoint
az network private-endpoint show -g rg-sql-prod -n pe-sql-app-prod-eastus
```

### Test Connectivity

```bash
# From app subnet
sqlcmd -S sql-app-prod-eastus.database.windows.net -d AppDatabase -U sqladmin -P 'Password' -Q "SELECT @@VERSION"

# Should succeed if private endpoint route configured correctly
```

## Monitoring

### View Audit Logs in Log Analytics

```kusto
AzureDiagnostics
| where ResourceType == "SERVERS/DATABASES"
| where Category == "SQLSecurityAuditEvents"
| project TimeGenerated, OperationName, PrincipalName, Statement
| top 100
```

### Set Up Alerts

```bash
# Alert on failed logins
az monitor metrics alert create \
  --resource-group rg-sql-prod \
  --name "SQL-FailedLogins" \
  --description "Alert on SQL failed login attempts" \
  --scopes "/subscriptions/.../resourceGroups/rg-sql-prod/providers/Microsoft.Sql/servers/sql-app-prod-eastus" \
  --condition "avg failed_login_count > 10" \
  --window-size 5m \
  --evaluation-frequency 1m \
  --severity 2
```

## Verification scope and costs

The offline checks inspect compiled resource settings, conditions and dependencies. Verify private DNS resolution, identity access, audit delivery and backup recovery in an authorized environment. Auditing to storage requires an account ID. Azure Monitor diagnostics require a workspace ID. Managed application users require a separate SQL role grant. Zone redundancy depends on the selected SKU and region.

The database, private endpoint, retained backups, audit storage and ingested logs can incur charges. Use the Azure pricing calculator for the chosen SKU and region. For a disposable test, delete only the dedicated resource group after verification. Keep shared storage, networking and secrets outside the test group.
