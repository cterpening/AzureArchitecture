# Bicep Deployment - CI/CD Pipeline with Azure DevOps

This directory contains the Bicep implementation for deploying the Azure infrastructure required for a CI/CD pipeline using Azure DevOps.

## Prerequisites

- Azure CLI installed and configured
- Bicep CLI (included with Azure CLI 2.20.0+)
- Azure subscription with appropriate permissions
- Resource group created (or will be created during deployment)

## Deployment Steps

### 1. Login to Azure

```bash
az login
az account set --subscription <subscription-id>
```

### 2. Create Resource Group

```bash
az group create \
  --name myapp-dev-rg \
  --location eastus
```

### 3. Validate the Bicep Template

```bash
az deployment group validate \
  --resource-group myapp-dev-rg \
  --template-file main.bicep \
  --parameters parameters.example.json
```

### 4. Preview Changes (What-If)

```bash
az deployment group what-if \
  --resource-group myapp-dev-rg \
  --template-file main.bicep \
  --parameters parameters.example.json
```

### 5. Deploy the Infrastructure

```bash
az deployment group create \
  --resource-group myapp-dev-rg \
  --template-file main.bicep \
  --parameters parameters.example.json \
  --name cicd-pipeline-deployment
```

### 6. Deploy with Inline Parameters

Copy `parameters.example.json` to `parameters.json` and set the Key Vault resource ID and secret name for the SQL admin password.

```bash
az deployment group create \
  --resource-group myapp-dev-rg \
  --template-file main.bicep \
  --parameters parameters.json \
    projectName=myapp \
    environment=dev \
    enableMonitoring=true \
    enableKeyVault=true
```

## Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `projectName` | string | - | Name of the project (3-10 chars) |
| `environment` | string | `dev` | Environment (dev, staging, prod) |
| `location` | string | Resource Group location | Azure region |
| `appServiceSku` | string | `B1` | App Service Plan SKU |
| `sqlDatabaseSku` | string | `Basic` | SQL Database SKU |
| `sqlAdminUsername` | string | `sqladmin` | SQL admin username |
| `sqlAdminPassword` | securestring | - | SQL admin password (required) |
| `enableMonitoring` | bool | `true` | Enable Application Insights |
| `enableKeyVault` | bool | `true` | Enable Key Vault |
| `enableDeploymentSlots` | bool | `true` | Enable deployment slots |
| `deploymentSlotName` | string | `staging` | Name of deployment slot |
| `logRetentionDays` | int | `30` | Log retention (30-730 days) |
| `costCenter` | string | `Engineering` | Cost center tag |
| `tags` | object | `{}` | Additional resource tags |

## Outputs

After deployment, the following outputs are available:

- `resourceGroupName` - Name of the resource group
- `appServiceName` - Name of the App Service
- `appServiceUrl` - URL of the App Service
- `appServicePrincipalId` - Managed identity principal ID
- `deploymentSlotName` - Name of the deployment slot
- `deploymentSlotUrl` - URL of the deployment slot
- `sqlServerName` - Name of the SQL Server
- `sqlServerFqdn` - Fully qualified domain name of SQL Server
- `sqlDatabaseName` - Name of the SQL Database
- `storageAccountName` - Name of the Storage Account
- `keyVaultName` - Name of the Key Vault
- `keyVaultUri` - URI of the Key Vault
- `applicationInsightsName` - Name of Application Insights
- `applicationInsightsInstrumentationKey` - App Insights key (sensitive)
- `logAnalyticsWorkspaceName` - Name of Log Analytics Workspace

## Retrieve Outputs

```bash
az deployment group show \
  --resource-group myapp-dev-rg \
  --name cicd-pipeline-deployment \
  --query properties.outputs
```

## Update Deployment

To update an existing deployment, simply run the deployment command again with updated parameters:

```bash
az deployment group create \
  --resource-group myapp-dev-rg \
  --template-file main.bicep \
  --parameters parameters.example.json \
  --name cicd-pipeline-deployment
```

## Delete Resources

To delete all deployed resources:

```bash
az group delete \
  --name myapp-dev-rg \
  --yes \
  --no-wait
```

## Bicep Build and Validation

### Build Bicep to ARM Template

```bash
az bicep build --file main.bicep
```

This generates `main.json` ARM template.

### Lint Bicep File

```bash
az bicep lint --file main.bicep
```

### Decompile ARM to Bicep

If you have an ARM template and want to convert it to Bicep:

```bash
az bicep decompile --file template.json
```

## Common Issues

### Issue: Key Vault Access Denied

**Solution**: Ensure the deployment principal has `Key Vault Administrator` role or use `--parameters` to pass secrets securely.

### Issue: SQL Password Complexity

**Solution**: Password must be at least 8 characters and contain uppercase, lowercase, numbers, and special characters.

### Issue: Resource Name Conflicts

**Solution**: The template uses `uniqueString()` to generate unique suffixes. If conflicts occur, change the `projectName` parameter.

### Issue: Insufficient Permissions

**Solution**: Ensure you have `Contributor` role on the subscription or resource group.

## Security Best Practices

1. **Never commit `parameters.json` with real passwords** - Use Azure Key Vault or environment variables
2. **Use managed identities** - The template configures system-assigned managed identities
3. **Enable RBAC** - Key Vault uses RBAC authorization
4. **Use private endpoints** - For production, enable private endpoints (requires VNet)
5. **Rotate secrets regularly** - Implement secret rotation policies

## Integration with Azure DevOps

### Service Connection Setup

1. Create a service connection in Azure DevOps
2. Use the service principal for deployments
3. Store sensitive parameters in Azure DevOps variable groups

### Pipeline Example

```yaml
trigger:
  - main

pool:
  vmImage: 'ubuntu-latest'

variables:
  - group: 'cicd-pipeline-variables'

steps:
  - task: AzureCLI@2
    inputs:
      azureSubscription: 'Azure-Service-Connection'
      scriptType: 'bash'
      scriptLocation: 'inlineScript'
      inlineScript: |
        az deployment group create \
          --resource-group $(resourceGroupName) \
          --template-file bicep/main.bicep \
          --parameters \
            projectName=$(projectName) \
            environment=$(environment) \
            sqlAdminPassword=$(sqlAdminPassword)
```

## Additional Resources

- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure CLI Reference](https://learn.microsoft.com/en-us/cli/azure/)
- [App Service Documentation](https://learn.microsoft.com/en-us/azure/app-service/)
- [Azure DevOps Documentation](https://learn.microsoft.com/en-us/azure/devops/)