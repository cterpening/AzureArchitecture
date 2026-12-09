# Event-Driven Architecture - Example Code

This directory contains two deployable .NET 11 isolated worker projects.

## Build and publish

Install the .NET 11 SDK. Build each isolated worker separately so the Service Bus host and Event Grid host register only their own triggers.

```sh
dotnet publish EventGridWorker/EventGridWorker.csproj -c Release -o ./publish/event-grid
dotnet publish ServiceBusWorker/ServiceBusWorker.csproj -c Release -o ./publish/service-bus
```

Create separate zip files containing each publish folder's **contents**, including hidden files and host.json at the root. Use [OneDeploy](https://learn.microsoft.com/en-us/azure/azure-functions/functions-deployment-technologies#one-deploy) to publish each archive to its matching Flex app. After the Event Grid host registers ArchiveEvent, enable the archive subscription in the starter. ArchiveEvent writes a CloudEvent to the private event-archive container using the host identity. Duplicate delivery overwrites the same source-and-ID blob. The second example EventGridProcessor is an optional processing handler without a default subscription.

The Service Bus worker reads OrderTopic, OrderSubscription, EventTopic, EventSubscription and ServiceBusConnection__fullyQualifiedNamespace from the host. The templates supply the entity names they create. The sample dead-letter handler logs and completes messages, so verify its handling and retention policy before connecting an existing production subscription.

For the Event Grid worker, set `ArchiveBlobEndpoint` to the storage account's blob service URI and grant the executing identity access to the private `event-archive` container. Infra supplies these values in Azure. The Event Grid input uses CloudEvents v1.0. [Identity-based connections](https://learn.microsoft.com/en-us/azure/azure-functions/functions-reference#configure-an-identity-based-connection)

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
  "specversion": "1.0",
  "source": "https://contoso.com/orders",
  "type": "OrderCreated",
  "subject": "orders/12345",
  "time": "2024-04-24T12:00:00Z",
  "data": {
    "OrderId": "12345",
    "CustomerId": "customer-001",
    "Amount": 99.99
  }
}
```

### ServiceBusProcessor

Processes messages from Service Bus topics with:
- Message deserialization
- Dead-letter handling
- Manual message settlement

**Trigger**: Service Bus topic subscription

**Example Message**:
```json
{
  "OrderId": "12345",
  "status": "processing",
  "timestamp": "2024-04-24T12:00:00Z"
}
```

## Local Development

### 1. Start Azurite (for local storage)

```bash
# Using Docker
docker run -p 10000:10000 -p 10001:10001 -p 10002:10002 mcr.microsoft.com/azure-storage/azurite

# Or install Azurite globally
npm install -g azurite
azurite
```

### 2. Run the Event Grid worker

Install the .NET 11 SDK and Azure Functions Core Tools v4. From this examples directory, run the following with Azurite listening on its default ports.

```bash
cd EventGridWorker
export FUNCTIONS_WORKER_RUNTIME=dotnet-isolated
export AzureWebJobsStorage='UseDevelopmentStorage=true'
dotnet run
```

The host lists `ArchiveEvent` and `EventGridProcessor`. The following request invokes only the processing handler. It uses local host storage and needs no Azure credentials.

### 3. Send a local order event

Run this command in a second terminal.

```bash
curl -i -X POST 'http://localhost:7071/runtime/webhooks/EventGrid?functionName=EventGridProcessor' \
  -H 'Content-Type: application/cloudevents+json' \
  -H 'aeg-event-type: Notification' \
  -d '{
    "specversion": "1.0",
    "id": "local-order-1",
    "source": "https://contoso.com/orders",
    "type": "OrderCreated",
    "subject": "orders/12345",
    "data": {"OrderId": "12345", "CustomerId": "customer-001", "Amount": 99.99}
  }'
```

Expect HTTP 202. The host logs `Order created: OrderId=12345, CustomerId=customer-001, Amount=99.99` and `Successfully processed event: local-order-1`.

### 4. Test Service Bus Trigger

Start the Service Bus worker from its own project directory with `dotnet run`. Supply the broker connection and entity settings listed above, then send a test message to the topic using Service Bus Explorer or the Azure CLI.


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