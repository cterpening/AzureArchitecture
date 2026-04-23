# Serverless API - Example Function Code

This directory contains example Azure Functions code demonstrating the serverless API pattern.

## Overview

This is a .NET 8 isolated worker Functions app that provides a REST API for managing items. It demonstrates:
- HTTP-triggered functions
- CRUD operations
- Proper error handling
- Application Insights integration
- Health check endpoint

## Project Structure

```
examples/
├── HttpTrigger.cs          # HTTP trigger functions
├── Program.cs              # Application entry point
├── ServerlessApi.csproj    # Project file
├── host.json              # Function host configuration
└── README.md              # This file
```

## API Endpoints

### GET /api/items
Get all items.

### GET /api/items/{id}
Get a specific item by ID.

### POST /api/items
Create a new item.

**Request Body:**
```json
{
  "name": "Item Name",
  "description": "Item description"
}
```

### PUT /api/items/{id}
Update an existing item.

**Request Body:**
```json
{
  "name": "Updated Name",
  "description": "Updated description"
}
```

### DELETE /api/items/{id}
Delete an item.

### GET /api/health
Health check endpoint (anonymous access).

## Local Development

1. **Install prerequisites:**
   - .NET 8 SDK
   - Azure Functions Core Tools v4
   - Azure Storage Emulator or Azurite

2. **Restore dependencies:**
   ```bash
   dotnet restore
   ```

3. **Run locally:**
   ```bash
   func start
   ```

4. **Test endpoints:**
   ```bash
   # Get all items
   curl http://localhost:7071/api/items
   
   # Create item
   curl -X POST http://localhost:7071/api/items \
     -H "Content-Type: application/json" \
     -d '{"name":"Test Item","description":"Test"}'
   ```

## Deploying to Azure

1. **Build the project:**
   ```bash
   dotnet publish -c Release
   ```

2. **Deploy using Azure Functions Core Tools:**
   ```bash
   func azure functionapp publish <function-app-name>
   ```

3. **Deploy using Azure CLI:**
   ```bash
   az functionapp deployment source config-zip \
     --resource-group <rg-name> \
     --name <function-app-name> \
     --src publish.zip
   ```

## Configuration

### Application Settings

Required settings in Azure:
- `AzureWebJobsStorage`: Storage account connection string
- `APPLICATIONINSIGHTS_CONNECTION_STRING`: App Insights connection
- `FUNCTIONS_WORKER_RUNTIME`: dotnet-isolated

### Function Authorization

Functions use `AuthorizationLevel.Function` which requires a function key. The health check endpoint uses `AuthorizationLevel.Anonymous`.

## Integration with API Management

When deployed behind API Management:
1. API Management adds the function key automatically
2. Rate limiting is handled by APIM policies
3. CORS is configured in APIM
4. Subscription keys control access

## Monitoring

### Application Insights

The function automatically sends telemetry to Application Insights:
- Request tracking
- Dependency tracking
- Exception logging
- Custom metrics

### Logs

View logs in Azure Portal or using Azure CLI:
```bash
func azure functionapp logstream <function-app-name>
```

## Best Practices Demonstrated

1. **Isolated Worker Model**: Uses .NET isolated worker for better performance
2. **Dependency Injection**: Proper DI setup in Program.cs
3. **Logging**: ILogger injection for structured logging
4. **Error Handling**: Proper HTTP status codes and error messages
5. **Health Checks**: Anonymous health endpoint for monitoring
6. **RESTful Design**: Proper HTTP verbs and status codes

## Extending the Example

### Add Database Integration

```csharp
// Add Cosmos DB client
services.AddSingleton<CosmosClient>(sp =>
{
    var connectionString = Environment.GetEnvironmentVariable("CosmosDbConnectionString");
    return new CosmosClient(connectionString);
});
```

### Add Authentication

```csharp
[Function("GetItems")]
public async Task<HttpResponseData> GetItems(
    [HttpTrigger(AuthorizationLevel.Anonymous, "get", Route = "items")] HttpRequestData req,
    FunctionContext context)
{
    // Validate JWT token
    var principal = await ValidateTokenAsync(req);
    if (principal == null)
    {
        return req.CreateResponse(HttpStatusCode.Unauthorized);
    }
    // ... rest of function
}
```

### Add Caching

```csharp
// Add distributed cache
services.AddStackExchangeRedisCache(options =>
{
    options.Configuration = Environment.GetEnvironmentVariable("RedisConnectionString");
});
```

## Troubleshooting

### Function won't start locally
- Ensure Azure Storage Emulator or Azurite is running
- Check `local.settings.json` configuration
- Verify .NET 8 SDK is installed

### Function won't deploy
- Check function app runtime version (v4)
- Verify storage account connection
- Ensure correct publish profile

### High latency
- Check Application Insights for slow dependencies
- Consider using Premium plan to avoid cold starts
- Implement caching for frequently accessed data

## Additional Resources

- [Azure Functions .NET Isolated Worker](https://docs.microsoft.com/azure/azure-functions/dotnet-isolated-process-guide)
- [HTTP Trigger Documentation](https://docs.microsoft.com/azure/azure-functions/functions-bindings-http-webhook-trigger)
- [Best Practices](https://docs.microsoft.com/azure/azure-functions/functions-best-practices)