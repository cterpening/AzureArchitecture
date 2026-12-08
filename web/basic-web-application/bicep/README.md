# Basic Web Application - Bicep Deployment

This directory contains the Bicep infrastructure-as-code templates for deploying a basic web application on Azure.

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
   az group create --name basicweb-rg --location eastus
   ```

3. **Deploy the template:**
   ```bash
   az deployment group create \
     --resource-group basicweb-rg \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## Deployment Options

### Using Azure CLI with inline parameters

Copy `parameters.example.json` to `parameters.json` and set the Key Vault resource ID and secret name for the SQL admin password.

```bash
az deployment group create \
  --resource-group basicweb-rg \
  --template-file main.bicep \
  --parameters parameters.json \
    resourcePrefix=basicweb \
    sqlAadAdminLogin='admin@yourdomain.com' \
    sqlAadAdminObjectId='00000000-0000-0000-0000-000000000000'
```

### Using Azure PowerShell

```powershell
New-AzResourceGroup -Name basicweb-rg -Location eastus

New-AzResourceGroupDeployment `
  -ResourceGroupName basicweb-rg `
  -TemplateFile main.bicep `
  -TemplateParameterFile parameters.json
```

### Validate before deployment

```bash
az deployment group validate \
  --resource-group basicweb-rg \
  --template-file main.bicep \
  --parameters parameters.json
```

## What Gets Deployed

- **Resource Group**: Container for all resources
- **Log Analytics Workspace**: Centralized logging
- **Application Insights**: Application monitoring
- **Key Vault**: Secrets management
- **SQL Server**: Managed database server
- **SQL Database**: Application database
- **App Service Plan**: Hosting plan
- **App Service**: Web application host
- **Deployment Slot** (optional): Staging environment

## Configuration Parameters

Key parameters you should customize:

| Parameter | Description | Default |
|-----------|-------------|---------|
| `resourcePrefix` | Prefix for resource names | `basicweb` |
| `location` | Azure region | Resource group location |
| `sqlAdminPassword` | SQL admin password (secure) | Required |
| `sqlAadAdminLogin` | Azure AD admin email | Required |
| `sqlAadAdminObjectId` | Azure AD admin object ID | Required |
| `appServiceSku` | App Service plan tier | `B1` |
| `databaseSku` | SQL Database tier | `S0` |
| `enableStagingSlot` | Enable staging slot | `false` |

## Post-Deployment Steps

1. **Retrieve outputs:**
   ```bash
   az deployment group show \
     --resource-group basicweb-rg \
     --name main \
     --query properties.outputs
   ```

2. **Configure SQL Database firewall:**
   ```bash
   # Add your IP address
   az sql server firewall-rule create \
     --resource-group basicweb-rg \
     --server <sql-server-name> \
     --name AllowMyIP \
     --start-ip-address <your-ip> \
     --end-ip-address <your-ip>
   ```

3. **Deploy your application:**
   ```bash
   # Using Azure CLI
   az webapp deployment source config-zip \
     --resource-group basicweb-rg \
     --name <app-service-name> \
     --src app.zip
   ```

## Outputs

The deployment provides these outputs:

- `appServiceUrl`: URL of the deployed web application
- `appServiceName`: Name of the App Service
- `sqlServerFqdn`: Fully qualified domain name of SQL Server
- `keyVaultUri`: URI of the Key Vault
- `applicationInsightsInstrumentationKey`: App Insights key

## Cost Estimation

Approximate monthly costs (East US region):

- **Development (B1 + S0)**: ~$55/month
  - App Service Plan B1: ~$13
  - SQL Database S0: ~$15
  - Application Insights: ~$2-5 (usage-based)
  - Key Vault: ~$0.03
  - Storage: ~$1

- **Production (P1v2 + S1)**: ~$150/month
  - App Service Plan P1v2: ~$73
  - SQL Database S1: ~$30
  - Application Insights: ~$5-20 (usage-based)
  - Key Vault: ~$0.03
  - Storage: ~$1

## Cleanup

To remove all deployed resources:

```bash
az group delete --name basicweb-rg --yes --no-wait
```

## Troubleshooting

### Deployment fails with Key Vault name conflict
Key Vault names must be globally unique. Change the `resourcePrefix` parameter.

### SQL Server deployment fails
Ensure the `sqlAadAdminObjectId` is correct. Get it with:
```bash
az ad user show --id admin@yourdomain.com --query id -o tsv
```

### App Service won't start
Check Application Insights logs and ensure all required app settings are configured.

## Additional Resources

- [Azure App Service Documentation](https://docs.microsoft.com/azure/app-service/)
- [Azure SQL Database Documentation](https://docs.microsoft.com/azure/azure-sql/)
- [Bicep Documentation](https://docs.microsoft.com/azure/azure-resource-manager/bicep/)