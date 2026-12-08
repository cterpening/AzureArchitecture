# Basic Web Application - Example Code

This directory contains a simple .NET 10.0 web application that demonstrates the basic web application architecture pattern.

## Overview

This is a minimal API application that:
- Connects to Azure SQL Database
- Uses Application Insights for monitoring
- Provides a simple REST API for managing items
- Includes health check endpoints
- Demonstrates Entity Framework Core integration

## Prerequisites

- .NET 10.0 SDK
- An accessible SQL database for the items API. The home and health endpoints also run with an empty `DefaultConnection`.
- An Application Insights connection string to send telemetry to Azure.

## Project Structure

```
examples/
├── Program.cs              # Main application entry point
├── BasicWebApp.csproj      # Project file with dependencies
├── appsettings.json        # Configuration file
└── README.md              # This file
```

## Configuration

### Local Development

1. Update `appsettings.json` with your connection string:
   ```json
   {
     "ConnectionStrings": {
       "DefaultConnection": "Server=localhost;Database=AppDatabase;Trusted_Connection=True;"
     }
   }
   ```

2. Or use environment variables:
   ```bash
   export ConnectionStrings__DefaultConnection="Server=localhost;..."
   ```

### Azure Deployment

App Service resolves the production or staging application's Key Vault reference and exposes it under the connection-string name `DefaultConnection`. Configure the secret URI and authorize the corresponding site identity as described in the [starter instructions](../README.md#connect-the-sample-to-sql).

Choose a SQL identity with access to the target database. For managed identity authentication, grant that application's identity the required database permissions and include `Authentication=Active Directory Managed Identity` in its connection string. Alternatively, store a database-scoped SQL credential in the application secret. The sample uses Entity Framework's `EnsureCreatedAsync` at startup. Provision the `Items` table beforehand or grant schema creation permission in a disposable lab database.

## Running Locally

1. **Restore dependencies:**
   ```bash
   dotnet restore
   ```

2. **Run the application:**
   ```bash
   dotnet run
   ```

3. **Access the application:**
   - Root: http://localhost:5000/
   - Health: http://localhost:5000/health
   - API: http://localhost:5000/api/items

## API Endpoints

### GET /
Returns application information and status.

**Response:**
```json
{
  "message": "Basic Web Application",
  "environment": "Development",
  "timestamp": "2024-01-01T00:00:00Z"
}
```

### GET /health
Health check endpoint for monitoring.

**Response:** `200 OK` or `503 Service Unavailable`

### GET /api/items
Get all items from the database.

**Response:**
```json
[
  {
    "id": 1,
    "name": "Item 1",
    "description": "Description 1",
    "createdAt": "2024-01-01T00:00:00Z"
  }
]
```

### POST /api/items
Create a new item.

**Request Body:**
```json
{
  "name": "New Item",
  "description": "Item description"
}
```

**Response:** `201 Created` with location header

### GET /api/items/{id}
Get a specific item by ID.

**Response:** `200 OK` with item data or `404 Not Found`

## Deploying to Azure

### Using Azure CLI

1. **Build the application:**
   ```bash
   dotnet publish -c Release -o ./publish
   ```

2. **Create deployment package:**
   ```bash
   cd publish
   zip -r ../app.zip .
   cd ..
   ```

3. **Deploy to App Service:**
   ```bash
   az webapp deployment source config-zip \
     --resource-group basicweb-rg \
     --name your-app-service-name \
     --src app.zip
   ```

### Using Visual Studio

1. Right-click project → Publish
2. Select Azure → Azure App Service (Linux)
3. Select your subscription and App Service
4. Click Publish

### Using GitHub Actions

See the repository's `.github/workflows` directory for CI/CD pipeline examples.

## Environment Variables

The application uses these environment variables when deployed to Azure:

| Variable | Description | Set By |
|----------|-------------|--------|
| `ASPNETCORE_ENVIRONMENT` | Environment name | App Service configuration |
| `APPLICATIONINSIGHTS_CONNECTION_STRING` | App Insights connection | Terraform/Bicep deployment |
| `DefaultConnection` | Named SQLAzure connection string resolved from Key Vault | Optional Terraform or Bicep inputs |

## Database Migrations

This example uses `EnsureCreatedAsync()` for simplicity. For production, use EF Core migrations:

1. **Add migration:**
   ```bash
   dotnet ef migrations add InitialCreate
   ```

2. **Update database:**
   ```bash
   dotnet ef database update
   ```

3. **Generate SQL script:**
   ```bash
   dotnet ef migrations script -o migration.sql
   ```

## Monitoring

### Application Insights

The application automatically sends telemetry to Application Insights:
- Request tracking
- Dependency tracking (SQL queries)
- Exception logging
- Custom metrics

### Health Checks

The `/health` endpoint reports application responsiveness. Use the items API to exercise a configured SQL connection. When `DefaultConnection` is empty, the items endpoints return HTTP 503.

## Testing

### Manual Testing

```bash
# Test root endpoint
curl http://localhost:5000/

# Test health endpoint
curl http://localhost:5000/health

# Create an item
curl -X POST http://localhost:5000/api/items \
  -H "Content-Type: application/json" \
  -d '{"name":"Test Item","description":"Test Description"}'

# Get all items
curl http://localhost:5000/api/items

# Get specific item
curl http://localhost:5000/api/items/1
```

### Load Testing

Use Azure Load Testing or tools like Apache Bench:

```bash
ab -n 1000 -c 10 http://localhost:5000/
```

## Security Considerations

- **Managed Identity**: Use for Azure service authentication
- **HTTPS Only**: Enforced in production
- **Input Validation**: Add validation attributes to models
- **SQL Injection**: Protected by Entity Framework parameterization
- **Secrets**: Never commit connection strings or keys

## Performance Optimization

- **Connection Pooling**: Enabled by default in EF Core
- **Async/Await**: All database operations are async
- **Caching**: Consider adding response caching
- **CDN**: Use for static assets
- **Database Indexing**: Add indexes for frequently queried columns

## Troubleshooting

### Database Connection Issues

1. Check firewall rules in Azure SQL
2. Verify managed identity has database access
3. Check connection string format
4. Review Application Insights logs

### Application Won't Start

1. Check Application Insights logs
2. Verify all required environment variables are set
3. Check App Service logs in Azure Portal
4. Ensure correct .NET runtime version

### Performance Issues

1. Review Application Insights performance metrics
2. Check database query performance
3. Monitor App Service metrics (CPU, memory)
4. Consider scaling up or out

## Additional Resources

- [ASP.NET Core Documentation](https://docs.microsoft.com/aspnet/core/)
- [Entity Framework Core](https://docs.microsoft.com/ef/core/)
- [Application Insights](https://docs.microsoft.com/azure/azure-monitor/app/app-insights-overview)
- [Azure App Service](https://docs.microsoft.com/azure/app-service/)