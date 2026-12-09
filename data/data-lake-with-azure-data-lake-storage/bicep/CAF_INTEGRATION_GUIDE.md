# Data Lake with Cosmos DB - CAF Integration Guide

**Status**: ✅ CAF-Compliant Integration Complete

## Architecture

```
Data Lake Architecture (CAF-Compliant):

Network Layer:
├─ VNet with 3 subnets (storage, cosmos, compute)
├─ NSGs for security isolation
└─ Private endpoints for PaaS services

Storage Layer:
├─ Azure Data Lake Storage Gen2 (ADLS)
│  ├─ Raw layer (ingestion)
│  ├─ Curated layer (processed)
│  ├─ Consumption layer (analytics)
│  └─ Archive layer (retention)
└─ Blob and container soft delete enabled

Metadata & Processing:
├─ Cosmos DB (NoSQL metadata store)
│  ├─ Multi-region with auto-failover
│  ├─ Autoscale RU/s for cost optimization
│  └─ Continuous backup (60 days)
└─ Partitioned by data lake zone

Security:
├─ Key Vault (secrets management)
│  ├─ Purge protection (prod)
│  └─ RBAC with managed identity
├─ Network isolation via NSGs
└─ Encryption at rest (Azure-managed)

Monitoring:
├─ Log Analytics workspace
│  ├─ Storage metrics
│  ├─ Cosmos DB diagnostics
│  ├─ Key Vault audit logs
│  └─ 30-day retention
└─ Application Insights
```

## Modules Integrated

### 1. Network Security Module
- Virtual Network with 3 subnets
- Network Security Groups for tier isolation
- Service endpoints for PaaS

### 2. Key Vault Security Module
- Global secrets management
- Purge protection (production)
- Soft delete (90 days)
- RBAC with managed identity

### 3. Cosmos DB Security Module
- Multi-region with automatic failover
- Autoscale throughput (cost optimization)
- Continuous backup (60 days)
- Private endpoints ready
- Diagnostic logging

## Deployment

### Prerequisites
```bash
# Create resource group
az group create \
  --name rg-datalake-prod-eastus \
  --location eastus
```

### Deploy CAF-Compliant Data Lake
```bash
az deployment group create \
  --resource-group rg-datalake-prod-eastus \
  --template-file bicep/main_caf_compliant_datalake.bicep \
  --parameters \
    projectName="datalake" \
    environment="prod" \
    location="eastus" \
    storageReplicationType="GZRS" \
    storageAccessTier="Hot" \
    enableNetworkSecurity=true \
    vnetAddressSpace="10.0.0.0/16" \
    enableCosmosDb=true \
    cosmosDbSecondaryRegion="westus2" \
    enableCosmosAutoscale=true \
    cosmosMaxThroughput=10000 \
    logRetentionDays=90 \
    enableKeyVault=true
```

## Cost Analysis

### Storage
- ADLS Gen2 (GZRS): ~$23/TB/month
- Soft delete: retained data incurs storage charges

### Cosmos DB
- Autoscale (400-10000 RU/s): $60-400/month
- Multi-region failover: +100%
- Estimated: $200-800/month baseline

### Networking
- VNet: ~$0.5/month
- NSG: ~$0.5/month

### Monitoring
- Log Analytics: Pay-per-GB ingestion
- Application Insights: Free tier or pay-per-GB

**Monthly Estimate** (for 10TB data lake):
- Storage: $250-300
- Cosmos DB: $200-400
- Networking & Monitoring: ~$50
- **Total**: $500-750/month

## CAF Compliance Checklist

- [x] **Security**
  - Network segmentation (NSGs by tier)
  - Encryption at rest (Azure-managed)
  - RBAC with managed identity
  - Key Vault for secrets
  - Audit logging

- [x] **Reliability**
  - Multi-region Cosmos DB
  - Automatic failover
  - Backup & restore capability
  - 60-day backup retention

- [x] **Operational Excellence**
  - Infrastructure as Code (Bicep)
  - Comprehensive logging & monitoring
  - Diagnostics to Log Analytics
  - Blob and container soft delete enabled

- [x] **Cost Optimization**
  - Autoscale Cosmos DB RU/s
  - GRS/GZRS storage redundancy (optional)
  - Resource tagging for cost allocation
  - Right-sized compute tiers

- [x] **Performance Efficiency**
  - Zone-redundant deployment
  - Partitioned Cosmos DB for scalability
  - ADLS Gen2 for big data workloads

## Monitoring Queries

### Cosmos DB RU Consumption
```kusto
AzureDiagnostics
| where ResourceType == "COSMOSDB"
| where Category == "DataPlaneRequests"
| summarize AvgRUs = avg(RequestChargeInRUs) by bin(TimeGenerated, 5m)
```

### Storage Metrics
```kusto
AzureMetrics
| where Resource == "storageaccount"
| summarize TotalCapacity = max(Capacity) by TimeGenerated
```

### Key Vault Audit Trail
```kusto
AzureDiagnostics
| where ResourceType == "KEYVAULT"
| where Category == "AuditEvent"
```

## Post-Deployment Tasks

1. **Configure Private Endpoints** (if needed)
   ```bash
   az network private-endpoint create \
     --name pe-cosmos \
     --resource-group rg-datalake-prod-eastus \
     --vnet-name vnet-datalake-prod \
     --subnet cosmos-subnet \
     --private-connection-resource-id /subscriptions/.../cosmosdb \
     --group-ids Sql
   ```

2. **Setup RBAC for Data Lake Access**
   ```bash
   # Grant storage data contributor role
   az role assignment create \
     --role "Storage Blob Data Contributor" \
     --assignee-object-id <user-or-service-principal-id> \
     --scope /subscriptions/.../storageAccounts/st.../containers/curated
   ```

3. **Configure Data Lake Lifecycle**
   ```json
   {
     "rules": [
       {
         "name": "ArchiveOldData",
         "type": "Lifecycle",
         "definition": {
           "actions": {
             "baseBlob": {
               "tierToArchive": {
                 "daysAfterModificationGreaterThan": 90
               }
             }
           },
           "filters": {
             "blobTypes": ["blockBlob"]
           }
         }
       }
     ]
   }
   ```

## Troubleshooting

### Cosmos DB Throttling
- Monitor RU consumption in diagnostics
- Increase autoscale max if consistently hitting limits
- Review partition key distribution

### Storage Access Issues
- Check NSG rules allow compute subnet
- Verify RBAC role assignments
- Validate Key Vault access policies

### Monitoring Gaps
- Verify diagnostic settings are enabled
- Check Log Analytics workspace has data flowing
- Monitor retention and data volume

## Next Steps

1. Deploy to dev environment first
2. Validate data ingestion pipeline
3. Test failover scenarios
4. Monitor costs for first month
5. Scale to prod based on learnings
