# Event-Driven Architecture on Azure

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

This implementation demonstrates an event-driven architecture pattern on Azure, enabling loosely coupled, scalable, and resilient systems through asynchronous event processing. The architecture uses Azure Event Grid for event routing, Azure Service Bus for reliable messaging, Azure Functions for event processing, and Azure Logic Apps for workflow orchestration.

**Source**: [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven)

**Category**: Integration

**Status**: Implemented ✅

## Architecture

This solution implements a comprehensive event-driven architecture with the following components:

- **Event Grid Topic**: Central event routing hub for publishing and subscribing to events
- **Service Bus Namespace**: Reliable message queuing with topics and subscriptions
- **Azure Functions**: Serverless event processors for handling events
- **Logic Apps**: Workflow orchestration for complex event-driven processes
- **Storage Account**: Event storage and dead-letter queue for failed events
- **Application Insights**: Monitoring and diagnostics for event flows
- **Key Vault**: Secure storage for connection strings and secrets

### Key Features

- **Event Routing**: Event Grid for intelligent event routing with filtering
- **Reliable Messaging**: Service Bus topics and subscriptions with dead-lettering
- **Serverless Processing**: Azure Functions with Event Grid and Service Bus triggers
- **Workflow Orchestration**: Logic Apps for complex event-driven workflows
- **Event Replay**: Storage-based event archival for replay scenarios
- **Monitoring**: End-to-end event tracking with Application Insights
- **Security**: Managed identities and Key Vault integration

## Deployed Resources

### Core Resources
- **Event Grid Topic** (`Microsoft.EventGrid/topics`)
- **Service Bus Namespace** (`Microsoft.ServiceBus/namespaces`)
  - Topics and Subscriptions
  - Dead-letter queues
- **Function App** (`Microsoft.Web/sites`)
  - Consumption or Premium plan
  - Event Grid and Service Bus triggers
- **Logic App** (`Microsoft.Logic/workflows`)
  - Event-driven workflow definitions
- **Storage Account** (`Microsoft.Storage/storageAccounts`)
  - Event archive container
  - Function app storage
- **Application Insights** (`Microsoft.Insights/components`)
- **Key Vault** (`Microsoft.KeyVault/vaults`)
- **Log Analytics Workspace** (`Microsoft.OperationalInsights/workspaces`)

### Supporting Resources
- **App Service Plan** (if using Premium Functions)
- **Managed Identity** (System-assigned for Functions and Logic Apps)
- **Role Assignments** (Event Grid Data Sender, Service Bus Data Owner)

## Prerequisites

- Azure subscription with appropriate permissions
- Azure CLI or PowerShell
- Terraform >= 1.3 (for Terraform deployment)
- Azure Bicep CLI (for Bicep deployment)
- .NET 11 SDK (for Function app development)

## Deployment

### Using Terraform

1. **Initialize Terraform**:
   ```bash
   cd integration/event-driven-architecture
   terraform -chdir=terraform init
   ```

2. **Configure Variables**:
   ```bash
   cp terraform/terraform.tfvars.example terraform/terraform.tfvars
   # Edit terraform/terraform.tfvars with your values
   ```

3. **Review Plan**:
   ```bash
   terraform -chdir=terraform plan
   ```

4. **Deploy**:
   ```bash
   terraform -chdir=terraform apply
   ```

### Using Bicep

1. **Create Parameters File**:
   ```bash
   cd integration/event-driven-architecture/bicep
   cp parameters.example.json parameters.json
   # Edit parameters.json with your values
   ```

2. **Deploy**:
   ```bash
   az deployment group create \
     --resource-group <resource-group-name> \
     --template-file main.bicep \
     --parameters parameters.json
   ```

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `project_name` | Project name for resource naming | `eventdriven` |
| `environment` | Environment name (dev, staging, prod) | `dev` |
| `location` | Azure region | `eastus` |
| `enable_logic_apps` | Deploy Logic Apps workflow | `true` |
| `function_plan_sku` | Function App plan SKU | `FC1` (one Flex plan per worker) |
| `service_bus_sku` | Service Bus SKU | `Standard` |
| `enable_event_archive` | Create the private archive container | `true` |

### Event Grid Configuration

- **Event Schema**: Cloud Events v1.0
- **Delivery Retry**: 30 attempts over 24 hours
- **Dead-letter**: Enabled with blob storage destination
- **Filtering**: Subject and advanced filtering support

### Service Bus Configuration

- **Message TTL**: 14 days default
- **Max Delivery Count**: 10
- **Dead-letter**: Enabled on all subscriptions
- **Sessions**: Disabled by default (configurable)

## Usage

### Publishing Events to Event Grid

```bash
# Get Event Grid endpoint
EVENT_GRID_ENDPOINT=$(terraform -chdir=terraform output -raw event_grid_endpoint)
EVENT_GRID_KEY=$(terraform -chdir=terraform output -raw event_grid_key)

# Publish event
curl -X POST "$EVENT_GRID_ENDPOINT" \
  -H "aeg-sas-key: $EVENT_GRID_KEY" \
  -H "Content-Type: application/json" \
  -d '[{
    "id": "unique-event-id",
    "eventType": "OrderCreated",
    "subject": "orders/12345",
    "eventTime": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
    "data": {
      "orderId": "12345",
      "customerId": "customer-001",
      "amount": 99.99
    },
    "dataVersion": "1.0"
  }]'
```

### Sending Messages to Service Bus

```bash
# Get Service Bus connection string
SERVICE_BUS_CONNECTION=$(terraform -chdir=terraform output -raw service_bus_connection_string)

# Send message using Azure CLI
az servicebus topic message send \
  --namespace-name <namespace-name> \
  --topic-name orders \
  --body '{"orderId":"12345","status":"processing"}'
```

### Monitoring Events

```bash
# View Application Insights logs
az monitor app-insights query \
  --app <app-insights-name> \
  --analytics-query "traces | where message contains 'Event' | take 50"
```

## Event Flow Examples

### Order Processing Flow

1. **Order Created Event** → Event Grid Topic
2. **Event Grid** → Routes to multiple subscribers:
   - Function App (order validation)
   - Service Bus Topic (order processing)
   - Storage Account (event archive)
3. **Service Bus Subscription** → Function App (inventory check)
4. **Logic App** → Orchestrates fulfillment workflow
5. **Completion Event** → Published back to Event Grid

### Error Handling Flow

1. **Processing Failure** → Automatic retry (up to 10 times)
2. **Max Retries Exceeded** → Message moved to dead-letter queue
3. **Dead-letter Monitor** → Function App processes failed messages
4. **Alert** → Notification sent via Logic App

## Customization

### Adding Event Subscriptions

Edit `terraform/main.tf` or `main.bicep` to add new Event Grid subscriptions:

```hcl
resource "azurerm_eventgrid_event_subscription" "custom_subscription" {
  name  = "custom-subscription"
  scope = azurerm_eventgrid_topic.main.id

  webhook_endpoint {
    url = "https://your-endpoint.com/api/events"
  }

  subject_filter {
    subject_begins_with = "orders/"
  }
}
```

### Adding Service Bus Topics

```hcl
resource "azurerm_servicebus_topic" "custom_topic" {
  name         = "custom-topic"
  namespace_id = azurerm_servicebus_namespace.main.id
}

resource "azurerm_servicebus_subscription" "custom_subscription" {
  name               = "custom-subscription"
  topic_id           = azurerm_servicebus_topic.custom_topic.id
  max_delivery_count = 10
}
```

### Configuring Function Triggers

See `examples/` directory for sample Function code with Event Grid and Service Bus triggers.

## Operational Considerations

### Monitoring

- **Event Grid Metrics**: Publish success rate, delivery success rate, dropped events
- **Service Bus Metrics**: Active messages, dead-letter messages, incoming/outgoing messages
- **Function Metrics**: Execution count, execution duration, failures
- **Application Insights**: End-to-end transaction tracking with correlation IDs

### Scaling

- **Event Grid**: Automatically scales to handle millions of events per second
- **Service Bus**: Standard tier supports up to 1000 concurrent connections
- **Functions**: Consumption plan auto-scales based on event volume
- **Logic Apps**: Automatically scales based on workflow triggers

### Reliability

- **Event Grid**: Built-in retry with exponential backoff
- **Service Bus**: Message persistence with dead-lettering
- **Functions**: Automatic retry policies configurable per trigger
- **Dead-letter Handling**: Separate queues for failed message analysis

### Disaster Recovery

- **Event Grid**: Geo-redundant by default
- **Service Bus**: Geo-disaster recovery available in Premium tier
- **Storage**: GRS or GZRS for event archive
- **Functions**: Deploy to multiple regions with Traffic Manager

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.32 | $9.81 | $117.74 |
| Including example usage | $0.73 | $22.14 | $265.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Estimated Monthly Costs (Development)

- Event Grid: ~$0.60 per million operations
- Service Bus Standard: ~$10 base + $0.05 per million operations
- Functions Consumption: ~$0.20 per million executions
- Logic Apps: ~$0.000125 per action execution
- Storage: ~$0.02 per GB
- Application Insights: ~$2.30 per GB ingested

**Total Estimated**: $15-30/month for development workloads

### Cost Optimization

- Use Consumption plan for Functions in dev/test
- Enable event filtering to reduce unnecessary processing
- Implement message batching where possible
- Use Standard tier Service Bus for development
- Set appropriate message TTL to avoid storage costs

## Security Considerations

### Authentication & Authorization

- **Managed Identity**: Functions and Logic Apps use system-assigned identities
- **RBAC**: Least-privilege role assignments for Event Grid and Service Bus
- **Key Vault**: Connection strings and secrets stored securely
- **SAS Tokens**: Time-limited tokens for Event Grid publishing

### Network Security

- **Private Endpoints**: Optional for Event Grid, Service Bus, and Storage
- **VNet Integration**: Functions can be deployed in VNet
- **Service Endpoints**: Restrict access to Azure services only
- **Firewall Rules**: IP-based restrictions for Event Grid and Service Bus

### Data Protection

- **Encryption at Rest**: All data encrypted using Azure-managed keys
- **Encryption in Transit**: TLS 1.2+ for all communications
- **Event Validation**: Webhook signature validation for Event Grid
- **Message Validation**: Schema validation in Function code

## Known Limitations

- Event Grid has a 1MB event size limit
- Service Bus Standard tier has 256KB message size limit
- Consumption Functions have 5-minute execution timeout
- Event Grid webhook endpoints must respond within 30 seconds
- Service Bus sessions not enabled by default (requires configuration)

## Troubleshooting

### Events Not Being Delivered

1. Check Event Grid metrics for failed deliveries
2. Verify webhook endpoint is accessible and returns 200 OK
3. Check dead-letter storage for failed events
4. Verify Event Grid subscription filters

### Service Bus Messages Stuck

1. Check dead-letter queue for failed messages
2. Verify Function app is running and scaled
3. Check Application Insights for processing errors
4. Verify Service Bus connection string in Key Vault

### High Latency

1. Check Function cold start times (consider Premium plan)
2. Verify Service Bus is not throttled
3. Check Application Insights for slow dependencies
4. Consider message batching for high-volume scenarios

## Next Steps

1. **Deploy Sample Functions**: Use examples in `examples/` directory
2. **Configure Monitoring**: Set up alerts for failed events and dead-letters
3. **Implement Event Schemas**: Define and validate event schemas
4. **Add Integration Tests**: Test end-to-end event flows
5. **Enable Private Endpoints**: For production security
6. **Configure Geo-DR**: For Service Bus in production
7. **Implement Event Replay**: Use archived events for replay scenarios

## Additional Resources

- [Event-driven architecture style](https://learn.microsoft.com/en-us/azure/architecture/guide/architecture-styles/event-driven)
- [Azure Event Grid documentation](https://learn.microsoft.com/en-us/azure/event-grid/)
- [Azure Service Bus documentation](https://learn.microsoft.com/en-us/azure/service-bus-messaging/)
- [Azure Functions Event Grid trigger](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-event-grid)
- [Azure Logic Apps documentation](https://learn.microsoft.com/en-us/azure/logic-apps/)

## License

This implementation is provided as-is for reference and learning purposes.

## Flex worker deployment and cutover

The Event Grid and Service Bus workers each have a Linux FC1 plan, private package container and system-assigned identity with Storage Blob Data Owner on the storage account. Both run .NET 11 isolated. Native Terraform pins AzureRM 5.16.0 and requires `ARM_SUBSCRIPTION_ID`. Use unique resource names and an isolated state for an existing deployment. Applying this version to the old state may remove the shared plan and both existing hosts.

When upgrading an existing AzureRM 4 deployment, review the state-backed plan for the same Event Grid scope, `events` topic ARM ID, 30 delivery attempts, 1,440-minute lifetime and private dead-letter container. The storage account retains the 4.x setting that allows individual containers to opt into public access. All containers declared here are private. [AzureRM upgrade notes](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

1. Create a separate environment with `configure_archive_subscription = false` in Terraform or `configureArchiveSubscription=false` in Bicep. Keep the existing event routes and production consumers active. The deployment identity needs permission to create the configured role assignments and write the existing Key Vault secrets.
2. Wait for storage and messaging grants to propagate, then publish the [two worker packages](examples/README.md) to their matching Flex apps with OneDeploy. Use isolated broker subscriptions for validation to avoid consuming production messages twice.
3. Verify the registered functions, send test messages and confirm checkpointing and archived payloads. With the archive container enabled, set the archive-subscription flag to true to attach ArchiveEvent.
4. Switch producers and consumers once, drain outstanding deliveries, check dead letters and retain the original hosts until the rollback window closes. Retire them explicitly. [Functions Flex migration](https://learn.microsoft.com/en-us/azure/azure-functions/migration/migrate-plan-consumption-to-flex)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-eventgrid-topic 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventgrid-topic/azurerm/0.2.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/event-driven-architecture/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-grid/topic 0.10.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-grid/topic/0.10.0/avm/res/event-grid/topic). The module explicitly requires TLS 1.2 for publishers when the original starter leaves the minimum unspecified.
