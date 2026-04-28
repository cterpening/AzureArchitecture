# Azure OpenAI Chat Baseline - Bicep Deployment

This directory contains Bicep templates for deploying the Azure OpenAI Chat Baseline architecture.

## Prerequisites

- Azure CLI installed and configured
- Bicep CLI installed (`az bicep install`)
- Azure subscription with appropriate permissions
- Access to Azure OpenAI Service (requires application approval)

## Quick Start

1. **Copy and customize parameters:**
   ```bash
   cp parameters.example.json parameters.json
   # Edit parameters.json with your values
   ```

2. **Deploy the infrastructure:**
   ```bash
   az deployment sub create \
     --location eastus \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## Deployment Options

### Basic Deployment (Public Endpoints)

```bash
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters projectName=myapp \
               environment=dev \
               enablePrivateEndpoints=false
```

### Secure Deployment (Private Endpoints)

```bash
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters projectName=myapp \
               environment=prod \
               enablePrivateEndpoints=true \
               vnetAddressSpace='10.0.0.0/16'
```

### With Content Safety

```bash
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters projectName=myapp \
               environment=prod \
               enableContentSafety=true
```

## Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `projectName` | string | - | Name of the project (required) |
| `environment` | string | - | Environment name (dev, test, prod) |
| `location` | string | eastus | Azure region |
| `openaiSkuName` | string | S0 | Azure OpenAI SKU |
| `gptModelName` | string | gpt-4 | GPT model name |
| `gptModelVersion` | string | 0613 | GPT model version |
| `searchSku` | string | standard | Cognitive Search SKU |
| `enableSemanticSearch` | bool | true | Enable semantic search |
| `enablePrivateEndpoints` | bool | false | Enable private endpoints |
| `enableContentSafety` | bool | false | Enable Azure Content Safety |

See `parameters.example.json` for all available parameters.

## Outputs

The deployment provides the following outputs:

- `resourceGroupName` - Name of the resource group
- `openaiEndpoint` - Azure OpenAI endpoint URL
- `searchEndpoint` - Cognitive Search endpoint URL
- `appServiceUrl` - Application URL
- `keyVaultName` - Key Vault name for secrets

## Post-Deployment Steps

1. **Deploy application code:**
   ```bash
   az webapp deployment source config-zip \
     --resource-group <resource-group-name> \
     --name <app-service-name> \
     --src app.zip
   ```

2. **Upload documents to storage:**
   ```bash
   az storage blob upload-batch \
     --account-name <storage-account-name> \
     --destination documents \
     --source ./documents
   ```

3. **Create search index:**
   - Use Azure Portal or REST API to create the search index
   - Configure vector search with embeddings
   - Set up indexer to process documents

## Validation

Validate the Bicep template before deployment:

```bash
az bicep build --file main.bicep
```

## Clean Up

To delete all resources:

```bash
az group delete --name rg-<projectName>-<environment> --yes --no-wait
```

## Architecture

This Bicep template deploys:

- Azure OpenAI Service with GPT-4 and embeddings
- Azure Cognitive Search with semantic search
- Azure Cosmos DB for chat history
- Azure Storage for documents
- Azure App Service for the web application
- Azure Key Vault for secrets
- Application Insights for monitoring
- Optional: Private endpoints and VNet
- Optional: Azure Content Safety

## Troubleshooting

### Deployment Fails with "Resource Not Available"

Azure OpenAI is not available in all regions. Try deploying to:
- East US
- South Central US
- West Europe

### "Quota Exceeded" Error

Request quota increase for Azure OpenAI in the Azure Portal.

### Private Endpoint Connection Issues

Ensure DNS resolution is configured correctly for private endpoints.

## Support

For issues and questions:
- Review the main [README.md](../README.md)
- Check [ARCHITECTURE.md](../ARCHITECTURE.md) for design details
- See [examples/](../examples/) for sample code

## License

This project is licensed under the MIT License.