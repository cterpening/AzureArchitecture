# Bicep Deployment - Event Hubs and Azure Functions

This folder contains the Bicep implementation of the Event Hubs and Azure Functions architecture. It deploys the same infrastructure as the Terraform configuration in the parent directory.

## Prerequisites

- Azure CLI with Bicep support (Azure CLI 2.20.0 or later)
- Azure subscription with appropriate permissions
- Bicep CLI (comes with Azure CLI)

## Verify Bicep Installation

```bash
az bicep version
```

If Bicep is not installed, install it:
```bash
az bicep install
```

## Deployment Steps

### 1. Login to Azure

```bash
az login
```

### 2. Set Your Subscription

```bash
# List available subscriptions
az account list --output table

# Set the subscription you want to use
az account set --subscription "<subscription-id-or-name>"
```

### 3. Create Resource Group

```bash
az group create \
  --name rg-eventhub-func-dev \
  --location eastus
```

### 4. Validate the Deployment

```bash
az deployment group validate \
  --resource-group rg-eventhub-func-dev \
  --template-file main.bicep \
  --parameters parameters.json
```

### 5. Deploy the Infrastructure

```bash
az deployment group create \
  --resource-group rg-eventhub-func-dev \
  --template-file main.bicep \
  --parameters parameters.json \
  --name eventhub-func-deployment
```

### 6. View Deployment Outputs

```bash
# View all outputs
az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment \
  --query properties.outputs

# View specific output (e.g., function app name)
az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment \
  --query properties.outputs.functionAppName.value \
  --output tsv
```

## Parameters

The `parameters.json` file contains all configurable values. Key parameters include:

### Project Configuration
- `projectName`: Project name for resource naming (default: "eventhub-func")
- `environment`: Environment name (default: "dev")
- `location`: Azure region (default: "eastus")

### Event Hubs Configuration
- `eventhubSku`: SKU tier - Basic, Standard, or Premium (default: "Standard")
- `eventhubCapacity`: Throughput units (default: 2)
- `eventhubPartitionCount`: Number of partitions (default: 4)
- `eventhubMessageRetention`: Retention in days (default: 1)
- `enableAutoInflate`: Enable auto-inflate (default: true)
- `maximumThroughputUnits`: Max throughput units (default: 10)

### Function App Configuration
- `functionAppPlanType`: Plan type - Premium or Dedicated (default: "Premium")
- `functionAppSku`: SKU name (default: "EP1")
- `functionAppRuntime`: Runtime stack - dotnet-isolated, node, python, or java (default: "dotnet-isolated")
- `functionAppRuntimeVersion`: Runtime version (default: "10.0" for .NET isolated)
- `functionAppWorkerCount`: Number of workers (default: 1)
- `maximumElasticWorkerCount`: Max elastic workers (default: 10)

### Storage Configuration
- `storageAccountTier`: Storage tier - Standard or Premium (default: "Standard")
- `storageAccountReplicationType`: Replication type - LRS, GRS, ZRS, etc. (default: "ZRS")

### Monitoring Configuration
- `enableApplicationInsights`: Enable monitoring (default: true)
- `logAnalyticsRetentionDays`: Log retention days (default: 30)

### Security Configuration
- `enableManagedIdentity`: Enable managed identity (default: true)

## Customizing Parameters

### Option 1: Edit parameters.json
Modify the `parameters.json` file with your desired values.

### Option 2: Override at Deployment Time
```bash
az deployment group create \
  --resource-group rg-eventhub-func-dev \
  --template-file main.bicep \
  --parameters parameters.json \
  --parameters projectName=myproject environment=prod location=westus2
```

### Option 3: Use Parameter File Per Environment
Create separate parameter files:
- `parameters.dev.json`
- `parameters.staging.json`
- `parameters.prod.json`

Then deploy with:
```bash
az deployment group create \
  --resource-group rg-eventhub-func-prod \
  --template-file main.bicep \
  --parameters parameters.prod.json
```

## What Gets Deployed

This Bicep template deploys:

1. **Event Hubs Namespace** - High-throughput event ingestion
2. **Event Hub** - Individual event hub with configurable partitions
3. **Event Hub Authorization Rule** - Listen-only access for Function App
4. **Storage Account** - Function app backend and checkpointing
5. **Storage Container** - Checkpoint storage for Event Hubs
6. **App Service Plan** - Hosting plan for Function App (if not Consumption)
7. **Linux Function App** - Serverless event processing
8. **Log Analytics Workspace** - Centralized logging (if monitoring enabled)
9. **Application Insights** - Application performance monitoring (if enabled)
10. **Diagnostic Settings** - Logging configuration for Event Hubs and Function App

## Post-Deployment Steps

### 1. Deploy Function Code

Using Azure CLI:
```bash
# Get the function app name from outputs
FUNCTION_APP_NAME=$(az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment \
  --query properties.outputs.functionAppName.value \
  --output tsv)

# Deploy your function code
az functionapp deployment source config-zip \
  --resource-group rg-eventhub-func-dev \
  --name $FUNCTION_APP_NAME \
  --src path/to/your/function.zip
```

### 2. Test Event Processing

Send test events to Event Hub:
```bash
# Get Event Hub connection string (secure output)
az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment \
  --query properties.outputs.eventhubConnectionString.value \
  --output tsv
```

### 3. Monitor Performance

View monitoring URLs from outputs:
```bash
az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment \
  --query properties.outputs.monitoringUrls.value
```

## Cleanup

To delete all deployed resources:

```bash
az group delete \
  --name rg-eventhub-func-dev \
  --yes \
  --no-wait
```

## Differences from Terraform

While this Bicep implementation deploys equivalent infrastructure to the Terraform version, there are some minor differences:

1. **Resource Naming**: Bicep uses `uniqueString()` for suffix generation, which may produce different suffixes than Terraform's `random_string`
2. **Syntax**: Bicep uses declarative ARM template syntax vs. Terraform's HCL
3. **State Management**: Bicep deployments are tracked in Azure, while Terraform uses state files
4. **Outputs**: Both provide the same outputs, but access methods differ

## Troubleshooting

### Deployment Fails with "Name Already Exists"
Resource names must be globally unique. Modify the `projectName` or `environment` parameters.

### Bicep Version Issues
Ensure you have the latest Bicep version:
```bash
az bicep upgrade
```

### Validation Errors
Run validation before deployment:
```bash
az deployment group validate \
  --resource-group rg-eventhub-func-dev \
  --template-file main.bicep \
  --parameters parameters.json
```

### View Deployment Logs
```bash
az deployment group show \
  --resource-group rg-eventhub-func-dev \
  --name eventhub-func-deployment
```

## Additional Resources

- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Functions Documentation](https://learn.microsoft.com/en-us/azure/azure-functions/)
- [Event Hubs Documentation](https://learn.microsoft.com/en-us/azure/event-hubs/)
- [Bicep Best Practices](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/best-practices)