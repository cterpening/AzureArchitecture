# Serverless API example

This C# project targets **.NET 11** using Azure Functions v4 and the isolated worker. It demonstrates six HTTP routes. Item responses are examples. Create, update and delete do not persist data.

| Method | Path | Result |
|---|---|---|
| GET | `/api/health` | Anonymous health check |
| GET | `/api/items` | Sample item list |
| GET | `/api/items/{id}` | Sample item with the supplied integer ID |
| POST | `/api/items` | 201 and a Location header for a valid body |
| PUT | `/api/items/{id}` | 200 for a valid ID and body |
| DELETE | `/api/items/{id}` | 204 for a valid ID |

## Build and test locally

Install the .NET 11 SDK. For the HTTP host, install Azure Functions Core Tools v4 with .NET 11 support and Azurite. These commands run from this directory. [Isolated-worker requirements](https://learn.microsoft.com/en-us/azure/azure-functions/dotnet-isolated-process-guide#net-11)

```shell
dotnet test ../tests/dotnet/ServerlessApi.Tests.csproj -c Release
dotnet publish ServerlessApi.csproj -c Release
```

Start Azurite locally using `azurite`. Create an untracked `local.settings.json` in this directory with the following emulator settings, then run `func start`. Local Core Tools disables HTTP key enforcement by default.

```json
{
  "IsEncrypted": false,
  "Values": {
    "AzureWebJobsStorage": "UseDevelopmentStorage=true",
    "FUNCTIONS_WORKER_RUNTIME": "dotnet-isolated"
  }
}
```

```shell
curl http://localhost:7071/api/health
curl -i -X POST http://localhost:7071/api/items -H "Content-Type: application/json" -d '{"name":"Test item"}'
```

## Azure configuration

The templates set the Flex runtime in the hosting configuration and grant the app identity access to storage. When monitoring is enabled, the host and worker use OpenTelemetry with the Application Insights connection string. In Azure the item routes require a function key. The configured APIM backend supplies that key and can separately require a subscription key from callers.

After provisioning the Flex app and verifying identity access, publish the project using current Core Tools from this directory with `func azure functionapp publish <function-app-name>`. The hosting templates provision infrastructure separately from the application package. For an existing classic app, follow the side-by-side procedure before sending production traffic. [Migration and routing](../README.md#migrating-an-existing-classic-app) · [Flex deployment technologies](https://learn.microsoft.com/en-us/azure/azure-functions/functions-deployment-technologies)
