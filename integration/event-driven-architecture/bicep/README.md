# Event-Driven Architecture - Bicep Deployment

This directory contains Bicep templates for deploying the event-driven architecture on Azure.

## Prerequisites

- Azure CLI with Bicep support
- Azure subscription with appropriate permissions
- Resource group created (or use the deployment command to create one)

## Files

- `main.bicep` - Main Bicep template defining all resources
- `parameters.example.json` - Example parameters file

## Deployment Steps

### 1. Create Parameters File

Copy the example parameters file and customize it:

```bash
cp parameters.example.json parameters.json
```

Edit `parameters.json` with your desired values:
- `projectName`: Project name for resource naming
- `environment`: Environment (dev, staging, prod)
- `location`: Azure region
- `serviceBusSku`: Service Bus tier (Standard or Premium)
- `functionPlanSku`: Function App plan (Y1 for Consumption, EP1/EP2/EP3 for Premium)
- `enableLogicApps`: Whether to deploy Logic Apps
- `tags`: Additional resource tags

### 2. Validate Template

```bash
az deployment group validate \
  --resource-group <resource-group-name> \
  --template-file main.bicep \
  --parameters parameters.json
```

### 3. Deploy

#### Option A: Deploy to Existing Resource Group

```bash
az deployment group create \
  --resource-group <resource-group-name> \
  --template-file main.bicep \
  --parameters parameters.json \
  --name event-driven-deployment
```

#### Option B: Create Resource Group and Deploy

```bash
# Create resource group
az group create \
  --name rg-eventdriven-dev \
  --location eastus

# Deploy
az deployment group create \
  --resource-group rg-eventdriven-dev \
  --template-file main.bicep \
  --parameters parameters.json \
  --name event-driven-deployment
```

### 4. View Deployment Outputs

```bash
az deployment group show \
  --resource-group <resource-group-name> \
  --name event-driven-deployment \
  --query properties.outputs
```

## What Gets Deployed

### Core Resources
- **Event Grid Topic**: Central event routing hub
- **Service Bus Namespace**: Reliable messaging with topics and subscriptions
  - Orders topic with order-processor subscription
  - Events topic with event-processor subscription
- **Function Apps**: Two Function Apps for event processing
  - Event Grid processor
  - Service Bus processor
- **Logic App**: Workflow orchestration (if enabled)
- **Storage Account**: Event archive and Function storage
- **Key Vault**: Secure secret storage
- **Application Insights**: Monitoring and diagnostics
- **Log Analytics Workspace**: Centralized logging

### Configuration
- Managed identities for all compute resources
- RBAC role assignments for secure access
- Event Grid subscriptions for event routing
- Dead-letter queues for failed messages
- Connection strings stored in Key Vault

## Post-Deployment Steps

1. **Deploy Function Code**:
   ```bash
   # Get Function App names from outputs
   EVENTGRID_FUNC=$(az deployment group show \
     --resource-group <resource-group-name> \
     --name event-driven-deployment \
     --query properties.outputs.eventGridFunctionName.value -o tsv)
   
   SERVICEBUS_FUNC=$(az deployment group show \
     --resource-group <resource-group-name> \
     --name event-driven-deployment \
     --query properties.outputs.serviceBusFunctionName.value -o tsv)
   
   # Deploy your Function code
   # See examples/ directory for sample code
   ```

2. **Configure Logic App** (if enabled):
   - Open Logic App in Azure Portal
   - Design your workflow using the visual designer
   - Add Service Bus triggers and actions

3. **Test Event Publishing**:
   ```bash
   # Get Event Grid endpoint
   ENDPOINT=$(az deployment group show \
     --resource-group <resource-group-name> \
     --name event-driven-deployment \
     --query properties.outputs.eventGridEndpoint.value -o tsv)
   
   # Get Event Grid key from Key Vault
   KV_NAME=$(az deployment group show \
     --resource-group <resource-group-name> \
     --name event-driven-deployment \
     --query properties.outputs.keyVaultName.value -o tsv)
   
   KEY=$(az keyvault secret show \
     --vault-name $KV_NAME \
     --name EventGridKey \
     --query value -o tsv)
   
   # Publish test event
   curl -X POST "$ENDPOINT" \
     -H "aeg-sas-key: $KEY" \
     -H "Content-Type: application/json" \
     -d '[{
       "id": "test-event-1",
       "eventType": "TestEvent",
       "subject": "test/event",
       "eventTime": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
       "data": {"message": "Hello from Event Grid"},
       "dataVersion": "1.0"
     }]'
   ```

## Customization

### Modify Service Bus Topics

Add new topics by adding resources to `main.bicep`:

```bicep
resource customTopic 'Microsoft.ServiceBus/namespaces/topics@2022-10-01-preview' = {
  parent: serviceBusNamespace
  name: 'custom-topic'
  properties: {
    enablePartitioning: serviceBusSku == 'Standard'
    maxSizeInMegabytes: 1024
  }
}
```

### Add Event Grid Subscriptions

```bicep
resource customSubscription 'Microsoft.EventGrid/eventSubscriptions@2023-12-15-preview' = {
  name: 'custom-subscription'
  scope: eventGridTopic
  properties: {
    destination: {
      endpointType: 'WebHook'
      properties: {
        endpointUrl: 'https://your-endpoint.com/api/events'
      }
    }
  }
}
```

### Change Function Plan

For production workloads, consider Premium plan:

```json
{
  "functionPlanSku": {
    "value": "EP1"
  }
}
```

### Enable Premium Service Bus

For geo-disaster recovery and advanced features:

```json
{
  "serviceBusSku": {
    "value": "Premium"
  },
  "serviceBusCapacity": {
    "value": 1
  }
}
```

## Monitoring

### View Application Insights

```bash
APP_INSIGHTS=$(az deployment group show \
  --resource-group <resource-group-name> \
  --name event-driven-deployment \
  --query properties.outputs.applicationInsightsName.value -o tsv)

az monitor app-insights query \
  --app $APP_INSIGHTS \
  --analytics-query "traces | where timestamp > ago(1h) | take 50"
```

### Check Event Grid Metrics

```bash
TOPIC_ID=$(az deployment group show \
  --resource-group <resource-group-name> \
  --name event-driven-deployment \
  --query properties.outputs.eventGridTopicId.value -o tsv)

az monitor metrics list \
  --resource $TOPIC_ID \
  --metric PublishSuccessCount DeliverySuccessCount
```

## Cleanup

To remove all deployed resources:

```bash
az group delete \
  --name <resource-group-name> \
  --yes \
  --no-wait
```

## Troubleshooting

### Deployment Fails with RBAC Errors

Ensure you have sufficient permissions:
- `Owner` or `User Access Administrator` role on the resource group
- Or specific permissions to assign roles

### Function Apps Not Starting

1. Check Application Insights for errors
2. Verify storage account connection
3. Ensure managed identity has proper RBAC roles

### Events Not Being Delivered

1. Check Event Grid metrics for failed deliveries
2. Verify Event Grid subscription configuration
3. Check dead-letter storage for failed events

## Additional Resources

- [Bicep documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Event Grid Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.eventgrid/topics)
- [Service Bus Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.servicebus/namespaces)
- [Function Apps Bicep reference](https://learn.microsoft.com/en-us/azure/templates/microsoft.web/sites)