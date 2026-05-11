
# 3. Check NSG rules on app subnet
az network nsg rule list -g rg-basicweb-prod-eastus \
  --nsg-name nsg-basicweb-app-prod
```

### No Flow Logs in Log Analytics

```bash
# 1. Verify Network Watcher exists in region
az network watcher list -g NetworkWatcherRG -o table

# 2. Check storage account has flow logs enabled
az storage account show -g rg-basicweb-prod-eastus -n st*** --query properties.networkAcls

# 3. Query Log Analytics for NSG flow data
# KQL: AzureNetworkAnalytics_CL | take 10
```

---

## Migration from v1.0

### Step 1: Export Current Deployment

```bash
az deployment group show \
  -g rg-basicweb-prod-eastus \
  -n basicweb-deployment \
  --query properties.outputs
```

### Step 2: Deploy v2.0 (New)

Deploy main_updated.bicep to a **new resource group**:

```bash
az group create --name rg-basicweb-prod-eastus-v2 --location eastus

az deployment group create \
  -g rg-basicweb-prod-eastus-v2 \
  --template-file main_updated.bicep \
  --parameters parameters_caf_compliant.json
```

### Step 3: Migrate Data

```bash
# Export database from v1
OLD_SERVER=$(az sql server show -g rg-basicweb-prod-eastus -n sql-basicweb-*** --query fullyQualifiedDomainName -o tsv)

# Backup old database
sqlcmd -S $OLD_SERVER -d AppDatabase -Q "BACKUP DATABASE AppDatabase TO DISK = N'/var/opt/mssql/backup/app.bak'"

# Restore to new database (v2)
NEW_SERVER=$(az sql server show -g rg-basicweb-prod-eastus-v2 -n sql-basicweb-*** --query fullyQualifiedDomainName -o tsv)
sqlcmd -S $NEW_SERVER -d AppDatabase -Q "RESTORE DATABASE AppDatabase FROM DISK = N'/var/opt/mssql/backup/app.bak'"
```

### Step 4: Update Application Configuration

Update connection strings in app to point to v2 Key Vault:

```bash
KV_URI=$(az keyvault show -g rg-basicweb-prod-eastus-v2 -n kv-basicweb-*** --query properties.vaultUri -o tsv)

az webapp config appsettings set \
  -g rg-basicweb-prod-eastus-v2 \
  -n app-basicweb-*** \
  --settings KeyVaultUri=$KV_URI
```

---

## CAF Compliance Checklist

- [x] **Naming**: Resources follow CAF pattern
- [x] **Tagging**: All resources tagged (Environment, Owner, CostCenter, etc.)
- [x] **Security**: Network segmentation, IAM, encryption
- [x] **Reliability**: High availability design, automated backups
- [x] **Operational Excellence**: IaC (Bicep), monitoring, diagnostics, documentation
- [x] **Cost Optimization**: Service endpoints, right-sizing, reserved instances

---

## Next Steps

1. ✅ Deploy this updated template
2. ✅ Verify network connectivity and monitoring
3. ⬜ Apply to other reference architectures (multi-region, batch, etc.)
4. ⬜ Create security monitoring dashboards
5. ⬜ Document network runbooks for operations team
