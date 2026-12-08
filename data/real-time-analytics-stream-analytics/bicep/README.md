# Real-time Analytics with Stream Analytics - Bicep Deployment

This directory contains Bicep templates for deploying the Real-time Analytics solution using Azure Stream Analytics.

## Prerequisites

- Azure CLI installed and configured
- Azure subscription with appropriate permissions
- Bicep CLI (included with Azure CLI 2.20.0+)

## Files

- `main.bicep` - Main Bicep template with all resources
- `parameters.example.json` - Example parameters file

## Quick Start

### 1. Create Parameters File

```bash
cp parameters.example.json parameters.json
```

Edit `parameters.json` with your values, especially:
- `sqlAdminPassword` - Set the sample Key Vault resource ID and secret name
- `location` - Your preferred Azure region
- `environment` - dev, staging, or prod
- `tags` - Your organization's tags

### 2. Validate Template

```bash
az bicep build --file main.bicep
```

### 3. Deploy

```bash
# Login to Azure
az login

# Set subscription (if needed)
az account set --subscription "Your Subscription Name"

# Deploy to subscription scope
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters parameters.json \
  --name stream-analytics-deployment
```

### 4. View Outputs

```bash
az deployment sub show \
  --name stream-analytics-deployment \
  --query properties.outputs
```

## Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `location` | string | `eastus` | Azure region |
| `environment` | string | `dev` | Environment name |
| `eventHubPartitionCount` | int | `4` | Event Hub partitions |
| `eventHubRetentionDays` | int | `7` | Event retention days |
| `eventHubSku` | string | `Standard` | Event Hub SKU |
| `eventHubCapacity` | int | `2` | Throughput units |
| `enableEventHubAutoInflate` | bool | `true` | Enable auto-inflate |
| `eventHubMaximumThroughputUnits` | int | `10` | Max throughput units |
| `streamingUnits` | int | `3` | Stream Analytics SUs |
| `sqlAdminPassword` | securestring | - | SQL admin password |
| `sqlDatabaseSku` | string | `S1` | SQL Database SKU |
| `sqlDatabaseMaxSizeGb` | int | `10` | SQL Database size |
| `enableSqlOutput` | bool | `true` | Enable SQL output |
| `enableStorageOutput` | bool | `true` | Enable Storage output |
| `enableDiagnostics` | bool | `true` | Enable diagnostics |
| `logRetentionDays` | int | `30` | Log retention days |
| `tags` | object | `{}` | Resource tags |

## Post-Deployment Steps

### 1. Create SQL Table

Connect to the SQL Database and run:

```sql
CREATE TABLE dbo.AggregatedEvents (
    Id BIGINT IDENTITY(1,1) PRIMARY KEY,
    EventType NVARCHAR(50) NOT NULL,
    EventCount INT NOT NULL,
    AvgValue DECIMAL(18,2),
    MinValue DECIMAL(18,2),
    MaxValue DECIMAL(18,2),
    WindowEnd DATETIME2 NOT NULL,
    INDEX IX_WindowEnd (WindowEnd DESC),
    INDEX IX_EventType (EventType)
);
```

### 2. Start Stream Analytics Job

```bash
RESOURCE_GROUP=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.resourceGroupName.value -o tsv)
JOB_NAME=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.streamAnalyticsJobName.value -o tsv)

az stream-analytics job start \
  --resource-group $RESOURCE_GROUP \
  --name $JOB_NAME \
  --output-start-mode JobStartTime
```

### 3. Send Test Events

Get the Event Hub connection string:

```bash
# Get Event Hub namespace and name
EVENTHUB_NAMESPACE=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.eventHubNamespaceName.value -o tsv)
EVENTHUB_NAME=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.eventHubName.value -o tsv)

# Get connection string
az eventhubs eventhub authorization-rule keys list \
  --resource-group $RESOURCE_GROUP \
  --namespace-name $EVENTHUB_NAMESPACE \
  --eventhub-name $EVENTHUB_NAME \
  --name producer-send \
  --query primaryConnectionString -o tsv
```

Use the connection string with the example Python script in `../examples/`.

## Monitoring

### View Stream Analytics Metrics

```bash
az monitor metrics list \
  --resource $(az stream-analytics job show --resource-group $RESOURCE_GROUP --name $JOB_NAME --query id -o tsv) \
  --metric "InputEvents,OutputEvents,WatermarkDelay,ResourceUtilization" \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%SZ) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ)
```

### View Diagnostic Logs

```bash
# Get Log Analytics workspace ID
WORKSPACE_ID=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.logAnalyticsWorkspaceId.value -o tsv)

# Query logs
az monitor log-analytics query \
  --workspace $WORKSPACE_ID \
  --analytics-query "AzureDiagnostics | where ResourceProvider == 'MICROSOFT.STREAMANALYTICS' | order by TimeGenerated desc | take 50"
```

## Updating the Deployment

To update the deployment with new parameters:

```bash
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters parameters.json \
  --name stream-analytics-deployment
```

## Clean Up

To delete all resources:

```bash
RESOURCE_GROUP=$(az deployment sub show --name stream-analytics-deployment --query properties.outputs.resourceGroupName.value -o tsv)

az group delete --name $RESOURCE_GROUP --yes --no-wait
```

## Troubleshooting

### Deployment Fails

Check deployment status:

```bash
az deployment sub show \
  --name stream-analytics-deployment \
  --query properties.error
```

### Stream Analytics Job Not Starting

Check job status and errors:

```bash
az stream-analytics job show \
  --resource-group $RESOURCE_GROUP \
  --name $JOB_NAME \
  --query "{provisioningState:provisioningState,jobState:jobState}"
```

View diagnostic logs:

```bash
az monitor diagnostic-settings list \
  --resource $(az stream-analytics job show --resource-group $RESOURCE_GROUP --name $JOB_NAME --query id -o tsv)
```

### No Data in Outputs

1. Verify Stream Analytics job is running
2. Check input event rate in metrics
3. Review query syntax in Azure Portal
4. Check output connection settings

## Additional Resources

- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Stream Analytics Documentation](https://learn.microsoft.com/en-us/azure/stream-analytics/)
- [Azure CLI Reference](https://learn.microsoft.com/en-us/cli/azure/)

## Support

For issues with this Bicep template, please refer to the main README.md in the parent directory.