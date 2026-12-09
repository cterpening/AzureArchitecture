> Historical design notes. The [current Bicep deployment guide](README.md) covers the .NET 11 Flex Consumption template, its parameters and the supported publishing steps.

# Serverless API - CAF Integration Guide

**Status**: ✅ CAF-Compliant Architecture Ready

## Architecture Overview

This integration guide provides step-by-step instructions for deploying a secure, highly available serverless API following Azure Cloud Adoption Framework (CAF) best practices using Azure Functions, API Management, and Cosmos DB.

```
Serverless API Architecture (CAF-Compliant):

API Layer:
├─ Azure API Management (APIM)
│  ├─ Developer/Premium tier
│  ├─ Rate limiting & throttling
│  ├─ API versioning & documentation
│  ├─ OAuth 2.0/JWT authentication
│  └─ Built-in developer portal

Compute Layer:
├─ Azure Functions (Consumption/Premium plan)
│  ├─ HTTP-triggered endpoints
│  ├─ Autoscaling to 200 instances
│  ├─ Managed identity authentication
│  ├─ Queue/Timer triggers for async
│  └─ Node.js/C#/.NET runtime

Data Layer:
├─ Azure Cosmos DB (SQL API)
│  ├─ Multi-region replication
│  ├─ Autoscaling throughput (400-10000 RU/s)
│  ├─ Point-in-time restore
│  ├─ Private endpoints enabled
│  └─ Encryption at rest/in transit

Security Layer:
├─ Azure Key Vault
│  ├─ Connection strings & API keys
│  ├─ SSL certificates
│  ├─ Purge protection enabled
│  └─ RBAC with managed identity
├─ Virtual Network integration
│  ├─ Private endpoints for Cosmos DB
│  ├─ VNet integration for Functions
│  └─ Network Security Groups (NSGs)

Monitoring:
├─ Application Insights
│  ├─ Request/dependency tracking
│  ├─ Performance counters
│  ├─ Distributed tracing
│  └─ Custom metrics
├─ Log Analytics workspace
│  ├─ APIM diagnostic logs
│  ├─ Function execution logs
│  ├─ Cosmos DB audit logs
│  └─ 30-90 day retention
```

## Modules Integrated

### 1. API Management Module
- API versioning and documentation
- Rate limiting and quota policies
- OAuth 2.0 and JWT authentication
- Request/response transformation
- Caching for frequently accessed resources
- Developer portal for API consumers

### 2. Functions Module
- Managed identity for secure service-to-service auth
- VNet integration for private connectivity
- Premium plan for dedicated infrastructure
- Timer and queue-triggered processing
- Durable functions for orchestration

### 3. Cosmos DB Security Module
- Multi-region active-active setup
- Autoscale throughput optimization
- Private endpoint for private network access
- Encryption at rest with customer-managed keys
- Continuous backup (60 days)
- Point-in-time restore capability

### 4. Key Vault Security Module
- Connection string management
- API key rotation
- Soft delete and purge protection
- RBAC with managed identity
- Audit logging

## Prerequisites

```bash
# Required Azure CLI version
az --version  # 2.40+

# Required permissions
# - Function App Contributor
# - API Management Service Contributor
# - Cosmos DB Account Contributor
# - Key Vault Administrator
# - Network Contributor

# Optional: Runtime
# - Node.js 18+ or .NET 6+
# - Azure Functions Core Tools
```

## Deployment Steps

### Step 1: Create Resource Group

```bash
az group create \
  --name rg-serverlessapi-prod-eastus \
  --location eastus
```

### Step 2: Deploy with Bicep

```bash
az deployment group create \
  --resource-group rg-serverlessapi-prod-eastus \
  --template-file bicep/main.bicep \
  --parameters \
    projectName="serverlessapi" \
    environment="prod" \
    location="eastus" \
    functionsPlanType="Premium" \
    apimTier="Developer" \
    enableCosmosDb=true \
    cosmosDbSecondaryRegion="westus2" \
    enableVnetIntegration=true \
    enablePrivateEndpoints=true \
    vnetAddressSpace="10.0.0.0/16"
```

### Step 3: Create Function App

```bash
# Create storage account for functions
az storage account create \
  --name stfunc$(date +%s) \
  --resource-group rg-serverlessapi-prod-eastus \
  --location eastus \
  --sku Standard_LRS

# Create Function App (Premium Plan)
az functionapp create \
  --resource-group rg-serverlessapi-prod-eastus \
  --consumption-plan-location eastus \
  --runtime node \
  --runtime-version 18 \
  --functions-version 4 \
  --name func-serverlessapi-prod \
  --storage-account stfunc$(date +%s) \
  --os-type Linux

# Enable managed identity
az functionapp identity assign \
  --resource-group rg-serverlessapi-prod-eastus \
  --name func-serverlessapi-prod \
  --identities [system]
```

### Step 4: Deploy API Management

```bash
# Create API Management instance
az apim create \
  --name apim-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --publisher-name "API Team" \
  --publisher-email "api@example.com" \
  --sku-name Developer \
  --location eastus

# Import Function App API
az apim api import \
  --resource-group rg-serverlessapi-prod-eastus \
  --service-name apim-serverlessapi-prod \
  --api-id funcapi-v1 \
  --display-name "Function API v1" \
  --path /api/v1 \
  --service-url https://func-serverlessapi-prod.azurewebsites.net/api
```

### Step 5: Configure Cosmos DB

```bash
# Create Cosmos DB account
az cosmosdb create \
  --name cosmos-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --locations regionName=eastus failoverPriority=0 \
  --locations regionName=westus2 failoverPriority=1 \
  --enable-automatic-failover true \
  --max-staleness-prefix 100000 \
  --max-interval-in-seconds 86400

# Create database and container
az cosmosdb sql database create \
  --account-name cosmos-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --name serverlessdb

az cosmosdb sql container create \
  --account-name cosmos-serverlessapi-prod \
  --database-name serverlessdb \
  --resource-group rg-serverlessapi-prod-eastus \
  --name items \
  --partition-key-path /tenantId \
  --throughput 400
```

### Step 6: Configure Key Vault

```bash
# Create Key Vault
az keyvault create \
  --name kv-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --location eastus \
  --enable-purge-protection true \
  --enable-soft-delete true

# Get Cosmos DB connection string
COSMOS_CONN=$(az cosmosdb keys list \
  --name cosmos-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --type connection-strings \
  --query connectionStrings[0].connectionString \
  --output tsv)

# Store in Key Vault
az keyvault secret set \
  --vault-name kv-serverlessapi-prod \
  --name CosmosDbConnectionString \
  --value "$COSMOS_CONN"

# Grant Function App access
FUNC_PRINCIPAL=$(az functionapp identity show \
  --resource-group rg-serverlessapi-prod-eastus \
  --name func-serverlessapi-prod \
  --query principalId \
  --output tsv)

az keyvault set-policy \
  --name kv-serverlessapi-prod \
  --object-id $FUNC_PRINCIPAL \
  --secret-permissions get list
```

### Step 7: Configure Private Endpoints

```bash
# Get VNet ID
VNET_ID=$(az network vnet show \
  --resource-group rg-serverlessapi-prod-eastus \
  --name vnet-serverlessapi \
  --query id \
  --output tsv)

# Create private endpoint for Cosmos DB
az network private-endpoint create \
  --name pe-cosmos-serverlessapi \
  --resource-group rg-serverlessapi-prod-eastus \
  --vnet-name vnet-serverlessapi \
  --subnet backend \
  --private-connection-resource-id /subscriptions/<sub-id>/resourceGroups/rg-serverlessapi-prod-eastus/providers/Microsoft.DocumentDB/databaseAccounts/cosmos-serverlessapi-prod \
  --group-ids Sql
```

## Configuration Examples

### Function App Settings

```bash
# Configure application settings
az functionapp config appsettings set \
  --name func-serverlessapi-prod \
  --resource-group rg-serverlessapi-prod-eastus \
  --settings \
    CosmosDbConnectionString="@Microsoft.KeyVault(SecretUri=https://kv-serverlessapi-prod.vault.azure.net/secrets/CosmosDbConnectionString/)" \
    APPINSIGHTS_INSTRUMENTATIONKEY="<key>" \
    COSMOSDB_DATABASE="serverlessdb" \
    COSMOSDB_CONTAINER="items" \
    API_VERSION="v1"
```

### API Management Rate Limiting

```bash
# Create rate limit policy (per API)
az apim policy create \
  --resource-group rg-serverlessapi-prod-eastus \
  --service-name apim-serverlessapi-prod \
  --api-id funcapi-v1 \
  --policy-id policy \
  --value @- << 'EOF'
<policies>
  <inbound>
    <rate-limit calls="100" renewal-period="60" />
    <quota calls="1000" renewal-period="2592000" />
  </inbound>
  <backend>
    <forward-request />
  </backend>
  <outbound>
    <add-header name="X-Request-ID" exists-action="override">
      <value>@(context.RequestId)</value>
    </add-header>
  </outbound>
</policies>
EOF
```

### Function Code Example (Node.js)

```javascript
const { CosmosClient } = require("@azure/cosmos");
const { DefaultAzureCredential } = require("@azure/identity");

const endpoint = process.env.COSMOSDB_ENDPOINT;
const databaseId = process.env.COSMOSDB_DATABASE;
const containerId = process.env.COSMOSDB_CONTAINER;

const credential = new DefaultAzureCredential();
const client = new CosmosClient({ endpoint, aadCredentials: credential });

module.exports = async function (context, req) {
  try {
    const database = client.database(databaseId);
    const con