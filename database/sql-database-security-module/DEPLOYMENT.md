# SQL Database Security Module - Deployment Guide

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

### Deploy CAF-Compliant SQL Database

```bash
az deployment group create \
  --resource-group rg-sql-prod \
  --template-file database/sql-database-security-module/bicep/main_part1.bicep \
  --parameters \
    sqlServerName="sql-app-prod-eastus" \
    databaseName="AppDatabase" \
    environment="prod" \
    sqlAdminUsername="sqladmin" \
    sqlAdminPassword="YourSecurePassword@123" \
    sqlAadAdminLogin="your-email@contoso.com" \
    sqlAadAdminObjectId="<ObjectID>" \
    databaseSku="S1" \
    enableThreatDetection=true \
    threatDetectionEmail="security-team@contoso.com" \
    enableAuditing=true \
    auditStorageAccountId="/subscriptions/.../storageAccounts/staudit..." \
    enablePrivateEndpoint=true \
    privateEndpointSubnetId="/subscriptions/.../subnets/data-subnet" \
    vnetId="/subscriptions/.../virtualNetworks/vnet-..." \
    logAnalyticsWorkspaceId="/subscriptions/.../workspaces/law-sql-prod" \
    enableDiagnostics=true
```

## Post-Deployment Configuration

### 1. Create Database User for App Service

```bash
# Get app service managed identity details
APP_ID=$(az webapp identity show -g rg-sql-prod -n app-prod --query principalId -o tsv)
APP_NAME="app-prod"

# Connect to database and run T-SQL
sqlcmd -S sql-app-prod-eastus.database.windows.net -d AppDatabase -U sqladmin -P 'Password' -Q "
  CREATE USER [$APP_NAME] FROM EXTERNAL PROVIDER;
  ALTER ROLE db_datareader ADD MEMBER [$APP_NAME];
  ALTER ROLE db_datawriter ADD MEMBER [$APP_NAME];
"
```

### 2. Update Key Vault Secrets

```bash
KV_NAME="kv-app-prod-eastus"
SQL_SERVER="sql-app-prod-eastus.database.windows.net"
DB_NAME="AppDatabase"

# Store connection string (using SQL auth for now)
az keyvault secret set \
  --vault-name $KV_NAME \
  --name SqlConnectionString \
  --value "Server=tcp:$SQL_SERVER,1433;Initial Catalog=$DB_NAME;Persist Security Info=False;User ID=sqladmin;Password=Password;MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
```

### 3. Configure Storage Account Access Key for Auditing

```bash
# Get storage account key
STORAGE_KEY=$(az storage account keys list -n staudit... -g rg-sql-prod --query '[0].value' -o tsv)

# Update SQL Server auditing settings
az sql server audit-policy update \
  --resource-group rg-sql-prod \
  --server sql-app-prod-eastus \
  --storage-key $STORAGE_KEY \
  --state Enabled
```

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

## CAF Compliance Verification

- [x] Encryption at-rest (TDE): **Enabled**
- [x] Encryption in-transit (TLS 1.2): **Enforced**
- [x] Access control (RBAC): **Managed Identity**
- [x] Network isolation (Private Endpoint): **Configured**
- [x] Audit logging: **Enabled to Storage + Log Analytics**
- [x] Threat detection: **Enabled**
- [x] Backup strategy: **30-day retention + LTR**
- [x] Diagnostics: **All categories to Log Analytics**
- [x] Tagging: **CAF standards applied**
- [x] High availability: **Zone redundancy option**

## Cost Optimization

**Estimated Monthly Cost** (S1 SKU, eastus):
- SQL Database (S1): ~$30
- DTU: included in SKU
- Storage: ~$1-2/GB
- Backup storage: ~$0.10/GB/month
- Audit logs (Storage): ~$1-2/month
- Diagnostics (Log Analytics): Pay-per-GB

**Cost Savings**:
- Use private endpoints: Eliminates data transfer egress costs
- Right-size SKU: Start at S0 ($15), upgrade as needed
- Use serverless tier: Auto-pause when not in use (dev only)

## Migration from v1.0 → v2.0

See SQL_DATABASE_ASSESSMENT_part2.md for detailed migration guide.
