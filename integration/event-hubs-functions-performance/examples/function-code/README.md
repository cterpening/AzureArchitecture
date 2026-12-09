# Azure Function Code Example

This buildable .NET 10 isolated project processes batches from the configured Event Hub on the starter’s Premium or Dedicated Linux plan. Install the .NET 10 SDK, set the EventHubName and EventHubConnection application settings, and publish from this directory.

## Files

- **EventHubTrigger.cs**: C# function with Event Hubs trigger
- **host.json**: Function app configuration with performance tuning

## Performance Configuration

The `host.json` file includes optimized settings for high-throughput event processing:

### Event Hubs Settings
- `maxEventBatchSize: 100` - Process up to 100 events per batch
- `prefetchCount: 300` - Prefetch 300 events for better throughput
- `batchCheckpointFrequency: 1` - Checkpoint after each batch
- `targetUnprocessedEventThreshold: 1000` - Scale trigger threshold

### Retry Policy
- Exponential backoff strategy
- Maximum 3 retry attempts
- 2-30 second retry intervals

## Deployment

### Option 1: Azure CLI
```bash
# Build and publish
dotnet publish -c Release -o ./publish

# Create deployment package
cd publish
zip -r ../deploy.zip .
cd ..

# Deploy to Function App
az functionapp deployment source config-zip \
  --resource-group <resource-group-name> \
  --name <function-app-name> \
  --src deploy.zip
```

### Option 2: VS Code
1. Install Azure Functions extension
2. Right-click on the function app in Azure explorer
3. Select "Deploy to Function App"

### Option 3: GitHub Actions
```yaml
- name: Deploy to Azure Functions
  uses: Azure/functions-action@v1
  with:
    app-name: ${{ secrets.AZURE_FUNCTIONAPP_NAME }}
    package: './publish'
    publish-profile: ${{ secrets.AZURE_FUNCTIONAPP_PUBLISH_PROFILE }}
```

## Testing

### Send Test Events
```bash
# Using Azure CLI
az eventhubs eventhub send \
  --resource-group <resource-group-name> \
  --namespace-name <namespace-name> \
  --name <eventhub-name> \
  --body "Test message"
```

### Monitor Function Execution
```bash
# Stream logs
az functionapp log tail \
  --resource-group <resource-group-name> \
  --name <function-app-name>
```

## Performance Tuning Tips

1. **Batch Processing**: Process events in parallel within each batch
2. **Async Operations**: Use async/await for I/O operations
3. **Connection Pooling**: Reuse connections to external services
4. **Memory Management**: Dispose of resources properly
5. **Error Handling**: Implement proper error handling and logging

## Monitoring

Monitor your function performance in Application Insights:
- Execution time
- Success/failure rates
- Dependency calls
- Custom metrics

## Additional Languages

### Python Example
```python
import logging
import azure.functions as func

app = func.FunctionApp()

@app.event_hub_message_trigger(
    arg_name="events",
    event_hub_name="%EventHubName%",
    connection="EventHubConnection"
)
async def eventhub_trigger(events: List[func.EventHubEvent]):
    for event in events:
        logging.info(f'Processing event: {event.get_body().decode("utf-8")}')
```

### Node.js Example
```javascript
const { app } = require('@azure/functions');

app.eventHub('eventHubTrigger', {
    connection: 'EventHubConnection',
    eventHubName: '%EventHubName%',
    cardinality: 'many',
    handler: async (events, context) => {
        context.log(`Processing ${events.length} events`);
        
        for (const event of events) {
            context.log('Event:', event);
        }
    }
});
```

## Best Practices

1. **Idempotency**: Design functions to handle duplicate events
2. **Checkpointing**: Let the framework handle checkpointing automatically
3. **Scaling**: Configure appropriate partition count and function instances
4. **Monitoring**: Set up alerts for failures and performance degradation
5. **Testing**: Test with realistic event volumes before production