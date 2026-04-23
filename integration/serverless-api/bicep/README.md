# Serverless API - Bicep Deployment

This directory contains the Bicep infrastructure-as-code templates for deploying a serverless API with Azure Functions and API Management.

## Prerequisites

- Azure CLI installed and configured
- Azure subscription with appropriate permissions
- Bicep CLI (included with Azure CLI 2.20.0+)

## Quick Start

1. **Copy and configure parameters:**
   ```bash
   cp parameters.example.json parameters.json
   # Edit parameters.json with your values
   ```

2. **Create a resource group:**
   ```bash
   az group create --name svrlessapi-rg --location eastus
   ```

3. **Deploy the template:**
   ```bash
   az deployment group create \
     --resource-group svrlessapi-rg \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## What Gets Deployed

- **Log Analytics Workspace**: Centralized logging
- **Application Insights**: Application monitoring
- **Storage Account**: Function App storage
- **Key Vault**: Secrets management
- **App Service Plan**: Hosting plan for Functions
- **Function App**: Serverless compute
- **API Management**: API gateway and management
- **Cosmos DB** (optional): NoSQL database

## Key Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `resourcePrefix` | Prefix for resource names | `svrlessapi` |
| `functionAppPlanSku` | Function plan tier | `Y1` (Consumption) |
| `apimPublisherName` | API Management publisher | Required |
| `apimPublisherEmail` | Publisher email | Required |
| `apimSku` | API Management tier | `Developer_1` |
| `enableCosmosDb` | Deploy Cosmos DB | `false` |

## Post-Deployment Steps

1. **Deploy Function App code:**
   ```bash
   func azure functionapp publish <function-app-name>
   ```

2. **Get Function App key and update API Management:**
   ```bash
   # Get the function key
   az functionapp keys list \
     --resource-group svrlessapi-rg \
     --name <function-app-name>
   
   # Update Key Vault secret
   az keyvault secret set \
     --vault-name <key-vault-name> \
     --name FunctionAppKey \
     --value <function-key>
   ```

3. **Test the API through API Management:**
   ```bash
   curl https://<apim-name>.azure-api.net/api/<endpoint>
   ```

## Cost Estimation

Approximate monthly costs (East US region):

- **Development (Consumption + Developer APIM)**: ~$50/month
  - Function App (Consumption): ~$0 (free tier)
  - API Management (Developer): ~$50
  - Storage: ~$1
  - Application Insights: ~$2-5

- **Production (Premium + Standard APIM)**: ~$700/month
  - Function App (EP1): ~$150
  - API Management (Standard): ~$550
  - Storage: ~$1
  - Application Insights: ~$5-20

## Cleanup

```bash
az group delete --name svrlessapi-rg --yes --no-wait
```

## Additional Resources

- [Azure Functions Documentation](https://docs.microsoft.com/azure/azure-functions/)
- [API Management Documentation](https://docs.microsoft.com/azure/api-management/)
- [Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)