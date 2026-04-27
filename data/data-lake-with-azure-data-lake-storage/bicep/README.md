# Bicep Deployment

## Prerequisites
- Azure CLI with Bicep support
- Azure subscription
- Resource group target for deployment

## Files
- `main.bicep` - Main Bicep template
- `parameters.example.json` - Example parameter values

## Deployment
```bash
# Login to Azure
az login

# Set subscription
az account set --subscription <subscription-id>

# Create resource group
az group create --name rg-datalake-dev --location eastus

# Copy and customize parameters
cp parameters.example.json parameters.json

# Validate
az deployment group validate \
  --resource-group rg-datalake-dev \
  --template-file main.bicep \
  --parameters parameters.json

# Deploy
az deployment group create \
  --resource-group rg-datalake-dev \
  --template-file main.bicep \
  --parameters parameters.json \
  --name data-lake-deployment
```

## Parameters
- `projectName` - Project name used for resource naming
- `environment` - Environment name: `dev`, `test`, `stage`, or `prod`
- `location` - Azure region
- `storageReplicationType` - Storage redundancy option
- `storageAccessTier` - `Hot` or `Cool`
- `containerNames` - Data lake zones to create
- `logRetentionDays` - Log retention in days
- `enableKeyVault` - Whether to deploy Key Vault
- `tags` - Additional resource tags

## What Gets Deployed
- Data Lake Storage Gen2 account
- Private containers for raw, curated, consumption, and archive zones
- Log Analytics workspace
- Application Insights instance
- Optional Key Vault

## Post-Deployment
- Review deployment outputs for storage account and DFS endpoint
- Add RBAC assignments for data engineers, pipeline identities, and analytics consumers
- Integrate ingestion or analytics services as a separate layer