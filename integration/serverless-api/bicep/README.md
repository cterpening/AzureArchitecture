# Deploy the serverless API with Bicep

This template hosts the .NET 11 isolated Functions example on Linux Flex Consumption (FC1). It creates an API Management gateway, the Function app and plan, host and package storage, and Key Vault. Log Analytics and Application Insights are enabled by default. Cosmos DB is optional. The example's item handlers illustrate the HTTP contract and do not persist items. [Microsoft's .NET 11 Functions announcement](https://techcommunity.microsoft.com/blog/appsonazureblog/-net-11-is-now-generally-available-in-azure-functions/4571176)

## Deploy and publish

Use Azure CLI, Bicep, the .NET 11 SDK and Azure Functions Core Tools v4 with Flex and .NET 11 publishing support. Choose a region that offers Flex Consumption. The deployment identity needs permission to assign the storage role, configure API Management, and read Function host keys. Replace the publisher identity in `parameters.example.json` with your own details. [Flex Consumption infrastructure reference](https://learn.microsoft.com/azure/azure-functions/functions-infrastructure-as-code)

Run these Bash commands from this Bicep directory. An initial deployment with API configuration deferred lets the Function app acquire its storage permission and start before APIM retrieves the host key.

```bash
cp parameters.example.json parameters.json
group=svrlessapi-flex-staging-rg
prefix=svrlessflex
region=eastus
az group create --name "$group" --location "$region"

app=$(az deployment group create --resource-group "$group" --name serverless-host \
  --template-file main.bicep --parameters @parameters.json location="$region" resourcePrefix="$prefix" configureApiBackend=false \
  --query properties.outputs.functionAppName.value --output tsv)

(cd ../examples && func azure functionapp publish "$app")

az deployment group create --resource-group "$group" --name serverless-api \
  --template-file main.bicep --parameters @parameters.json location="$region" resourcePrefix="$prefix" configureApiBackend=true
```

If the host key is temporarily unavailable, check that the deployed host can access its storage account, allow time for RBAC propagation and repeat the last deployment. APIM keeps the default function host key in a secret named value. Redeploy the API configuration after rotating that key. The backend forwards it using `x-functions-key`. Key values stay out of template outputs.

The gateway exposes `GET /api/health`, `GET` and `POST /api/items`, and `GET`, `PUT`, and `DELETE /api/items/{id}`. When `apimSubscriptionRequired` is true, send a valid APIM subscription key in the `Ocp-Apim-Subscription-Key` header.

## Inputs and migration

| Input | Default | Behavior |
|---|---|---|
| `resourcePrefix` | `svrlessapi` | Use 1–23 lowercase alphanumeric characters. Storage and vault names are shortened to their Azure limits. |
| `functionAppPlanSku` | `FC1` | Linux Flex Consumption hosting. |
| `dotnetVersion` | `11.0` | The isolated worker runtime must match the published package. Selecting `10.0` requires a package targeting .NET 10. |
| `functionAppAlwaysOn` | `false` | Set true to fund one always-ready HTTP instance. The app uses 2,048 MB instances and can scale to 100. |
| `enableMonitoring` | `true` | Controls the workspace, Application Insights component, Function telemetry setting and APIM logger. When disabled, the three monitoring outputs are empty strings. |
| `logRetentionDays` | `30` | Retention for the monitoring workspace. |
| `configureApiBackend` | `true` | Controls the APIM named value, API, operations, backend and policy. Use false for a host-first incremental deployment. |
| `apimPublisherName`, `apimPublisherEmail` | Required | Publisher contact for the gateway. |
| `apimSku`, `apimSubscriptionRequired` | `Developer_1`, `true` | APIM SKU and client subscription requirement. |
| `enableCosmosDb` | `false` | Provisions the account, database and container independently of telemetry. |

For an existing Y1 or Elastic Premium deployment, stage FC1 in a **new resource group with a distinct prefix**. An incremental deployment can update a same-named live gateway or vault. This template manages the dedicated vault's access policies and reapplies its Function principal's grant. Reusing a vault can remove existing grants. Publish and test the separate app, verify its new identity, keys and downstream access, then switch traffic with the old gateway and app available for rollback. [Starter cutover procedure](../README.md#migrating-an-existing-classic-app) · [Microsoft migration guide](https://learn.microsoft.com/en-us/azure/azure-functions/migration/migrate-plan-consumption-to-flex)

The host identity receives Storage Blob Data Owner on the dedicated storage account. The private `function-releases` container holds published packages. Flex deployment and host storage use managed identity. The template uses the deployment storage account's blob endpoint. The host's account-name shortcut targets public Azure and requires explicit service URI settings in sovereign clouds. [Identity-based host storage](https://learn.microsoft.com/azure/azure-functions/functions-reference#connecting-to-host-storage-with-an-identity)

## Local verification

Run `python tests/validate.py --bicep <path-to-bicep-cli>`. It compiles the template locally and checks the runtime, identity and package storage dependencies, optional telemetry, APIM routing and rendered policy. Azure regional capacity, runtime startup and role propagation require a live environment. [Azure Functions pricing](https://azure.microsoft.com/pricing/details/functions/) and [API Management pricing](https://azure.microsoft.com/pricing/details/api-management/)
