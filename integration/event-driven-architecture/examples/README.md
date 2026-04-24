# Event-Driven Architecture - Example Code

This directory contains example code for implementing event processors using Azure Functions.

## Examples Included

1. **EventGridProcessor.cs** - Event Grid trigger function
2. **ServiceBusProcessor.cs** - Service Bus trigger function
3. **EventPublisher.cs** - Helper for publishing events
4. **host.json** - Function host configuration
5. **Program.cs** - Function app startup configuration

## Prerequisites

- .NET 8 SDK
- Azure Functions Core Tools v4
- Visual Studio Code or Visual Studio 2022

## Project Setup

### 1. Create Function App Project

```bash
# Create new directory
mkdir EventDrivenFunctions
cd EventDrivenFunctions

# Create Function App project
func init --worker-runtime dotnet-isolated --target-framework net8.0

# Add required packages
dotnet add package Microsoft.Azure.Functions.Worker.Extensions.EventGrid
dotnet add package Microsoft.Azure.Functions.Worker.Extensions.ServiceBus
dotnet add package Azure.Messaging.EventGrid
dotnet add package Azure.Messaging.ServiceBus
dotnet add package Azure.Identity
```

### 2. Copy Example Files

Copy the example files from this directory to your Function App project:

```bash
cp examples/*.cs EventDrivenFunctions/
cp examples/host.json EventDrivenFunctions/
```

### 3. Configure Local Settings

Create `local.settings.json`:

```json
{
  "IsEncrypted": false,
  "Values": {
    "AzureWebJobsStorage": "UseDevelopmentStorage=true",
    "FUNCTIONS_WORKER_RUNTIME": "dotnet-isolated",
    "EventGridTopicEndpoint": "https://your-topic.eastus-1.eventgrid.azure.net/api/events",
    "ServiceBusConnection__fullyQualifiedNamespace": "your-namespace.servicebus.windows.net"
  }
}
```

## Function Descriptions

### EventGridProcessor

Processes events from Event Grid with the following features:
- Cloud Events schema support
- Correlation ID tracking
- Error handling with retry
- Application Insights logging

**Trigger**: Event Grid subscription

**Example Event**:
```json
{
  "id": "unique-id",
  "source": "https://contoso.com/orders",
  "type": "OrderCreated",
  "subject": "orders/12345",
  "time": "2024-04-24T12:00:00Z",
  "data": {
    "orderId": "12345",
    "customerId": "customer-001",
    "amount": 99.99
  }
}
```

### ServiceBusProcessor

Processes messages from Service Bus topics with:
- Message deserialization
- Dead-letter handling
- Batch processing support
- Idempotent processing

**Trigger**: Service Bus topic subscription

**Example Message**:
```json
{
  "orderId": "12345",
  "status": "processing",
  "timestamp": "2024-04-24T12:00:00Z"
}
```

### EventPublisher

Helper class for publishing events to Event Grid:
- Managed identity authentication
- Batch event publishing
- Correlation ID propagation
- Retry logic

## Local Development

### 1. Start Azurite (for local storage)

```bash
# Using Docker
docker run -p 10000:10000 -p 10001:10001 -p 10002:10002 mcr.microsoft.com/azure-storage/azurite

# Or install Azurite globally
npm install -g azurite
azurite
```

### 2. Run Functions Locally

```bash
cd EventDrivenFunctions
func start
```

### 3. Test Event Grid Trigger

```bash
# Send test event to local endpoint
curl -X POST http://localhost:7071/runtime/webhooks/EventGrid?functionName=EventGridProcessor \
  -H "Content-Type: application/json" \
  -H "aeg-event-type: Notification" \
  -d '[{
    "id": "test-1",
    "source": "https://contoso.com/test",
    "type": "TestEvent",
    "subject": "test/event",
    "time": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
    "data": {"message": "Test event"}
  }]'
```

### 4. Test Service Bus Trigger

Use Azure Service Bus Explorer or Azure CLI to send test messages to your Service Bus topic.

## Deployment

### Deploy to Azure Function App

```bash
# Login to Azure
az login

# Get Function App name from Terraform/Bicep outputs
FUNCTION_APP_NAME="func-eg-eventdriven-dev-abc123"

# Publish
func azure functionapp publish $FUNCTION_APP_NAME
```

### Deploy with CI/CD

See the GitHub Actions workflow example in `.github/workflows/` (if available) or use Azure DevOps pipelines.

## Testing

### Unit Tests

Create a test project:

```bash
dotnet new xunit -n EventDrivenFunctions.Tests
cd EventDrivenFunctions.Tests
dotnet add reference ../EventDrivenFunctions/EventDrivenFunctions.csproj
dotnet add package Moq
dotnet add package Microsoft.Azure.Functions.Worker.Extensions.EventGrid
```

Example test:

```csharp
[Fact]
public async Task EventGridProcessor_ValidEvent_ProcessesSuccessfully()
{
    // Arrange
    var logger = new Mock<ILogger<EventGridProcessor>>();
    var processor = new EventGridProcessor(logger.Object);
    
    var cloudEvent = new CloudEvent(
        source: "https://contoso.com/test",
        type: "TestEvent",
        jsonSerializableData: new { message = "test" }
    );
    
    // Act
    await processor.Run(cloudEvent);
    
    // Assert
    logger.Verify(
        x => x.Log(
            LogLevel.Information,
            It.IsAny<EventId>(),
            It.Is<It.IsAnyType>((v, t) => v.ToString().Contains("Processing event")),
            null,
            It.IsAny<Func<It.IsAnyType, Exception, string>>()),
        Times.Once);
}
```

### Integration Tests

Test against actual Azure resources:

```bash
# Set environment variables
export EventGridTopicEndpoint="https://your-topic.eastus-1.eventgrid.azure.net/api/events"
export ServiceBusConnection__fullyQualifiedNamespace="your-namespace.servicebus.windows.net"

# Run integration tests
dotnet test --filter Category=Integration
```

## Monitoring

### Application Insights Queries

**View all events processed**:
```kusto
traces
| where message contains "Processing event"
| project timestamp, message, customDimensions
| order by timestamp desc
```

**Track event flow with correlation ID**:
```kusto
union traces, requests, dependencies
| where customDimensions.CorrelationId == "your-correlation-id"
| project timestamp, itemType, message, name
| order by timestamp asc
```

**Failed event processing**:
```kusto
exceptions
| where outerMessage contains "event"
| project timestamp, outerMessage, innermostMessage
| order by timestamp desc
```

## Best Practices

1. **Idempotency**: Always implement idempotent processing
2. **Correlation IDs**: Use correlation IDs for end-to-end tracing
3. **Error Handling**: Implement proper error handling and dead-letter processing
4. **Logging**: Log at appropriate levels with structured logging
5. **Configuration**: Use configuration for all environment-specific values
6. **Secrets**: Never hardcode secrets; use Key Vault or managed identity
7. **Testing**: Write unit and integration tests
8. **Monitoring**: Set up alerts for failures and performance issues

## Troubleshooting

### Function Not Triggering

1. Check Event Grid subscription is active
2. Verify Function App is running
3. Check Application Insights for errors
4. Verify managed identity has proper RBAC roles

### Messages Going to Dead-letter

1. Check exception logs in Application Insights
2. Verify message format matches expected schema
3. Check for timeout issues
4. Review max delivery count settings

### High Latency

1. Check Function cold start times
2. Review Application Insights performance data
3. Consider Premium plan for consistent performance
4. Optimize code for performance

## Additional Resources

- [Azure Functions .NET Isolated Worker](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide)
- [Event Grid trigger for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-event-grid-trigger)
- [Service Bus trigger for Azure Functions](https://learn.microsoft.com/en-us/azure/azure-functions/functions-bindings-service-bus-trigger)
- [Azure Functions best practices](https://learn.microsoft.com/en-us/azure/azure-functions/functions-best-practices)