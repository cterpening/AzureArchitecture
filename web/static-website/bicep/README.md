# Static Website - Bicep Deployment

This directory contains the Bicep infrastructure-as-code templates for deploying a static website with Azure Static Web Apps.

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
   az group create --name staticweb-rg --location eastus
   ```

3. **Deploy the template:**
   ```bash
   az deployment group create \
     --resource-group staticweb-rg \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## What Gets Deployed

- **Azure Static Web App**: Hosting for static content and SPAs
- **Application Insights** (optional): Monitoring
- **Log Analytics Workspace** (optional): Centralized logging

## Key Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `resourcePrefix` | Prefix for resource names | `staticweb` |
| `swaLocation` | Static Web App region | `eastus2` |
| `skuTier` | SKU tier (Free/Standard) | `Free` |
| `customDomain` | Custom domain name | `""` (empty) |
| `enableApplicationInsights` | Enable monitoring | `false` |

## Post-Deployment Steps

1. **Get the deployment token:**
   ```bash
   az staticwebapp secrets list \
     --name <static-web-app-name> \
     --resource-group staticweb-rg \
     --query properties.apiKey -o tsv
   ```

2. **Deploy your static site:**
   
   Using Azure CLI:
   ```bash
   az staticwebapp deploy \
     --name <static-web-app-name> \
     --resource-group staticweb-rg \
     --source ./dist
   ```

   Using GitHub Actions (automatic):
   - Connect your GitHub repository
   - Static Web Apps creates a workflow automatically
   - Push to trigger deployment

3. **Configure custom domain (if needed):**
   ```bash
   az staticwebapp hostname set \
     --name <static-web-app-name> \
     --resource-group staticweb-rg \
     --hostname www.example.com
   ```

## Cost Estimation

- **Free Tier**: $0/month
  - 100 GB bandwidth
  - 0.5 GB storage
  - Custom domains with free SSL
  - Automatic preview environments

- **Standard Tier**: ~$9/month
  - 100 GB bandwidth included
  - Additional bandwidth: $0.20/GB
  - Increased storage and build minutes
  - SLA support

## Cleanup

```bash
az group delete --name staticweb-rg --yes --no-wait
```

## Additional Resources

- [Azure Static Web Apps Documentation](https://docs.microsoft.com/azure/static-web-apps/)
- [Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)