# Serverless API with Azure Functions and API Management

This starter exposes six HTTP operations through Azure API Management (APIM). The sample C# worker demonstrates request handling and validation. It returns sample items and does not persist writes. [Example and local tests](examples/README.md) · [Architecture](ARCHITECTURE.md)

## Hosting and runtime support

Updated December 8, 2026. The application and its tests target **.NET 11**, using the isolated worker on Azure Functions v4. Both infrastructure implementations create a Linux Flex Consumption plan (`FC1`) with `dotnet-isolated` version `11.0`. The previous .NET 8 runtime reached end of support on November 10, 2026. Microsoft lists .NET 11 support through November 14, 2028. [Functions runtime support](https://learn.microsoft.com/en-us/azure/azure-functions/functions-versions?tabs=csharp) · [.NET support dates](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core)

## What the starter deploys

- A Flex Function App, a private deployment container, host storage and storage access for the app's managed identity.
- API Management with a subscription-key option, a Functions backend, CORS, rate limiting and the six routes from the sample.
- A Key Vault. Application Insights and its Log Analytics workspace are enabled by default. The optional Cosmos DB resources support extending the example.

The Terraform entry point and its example inputs are in this directory. Bicep deploys at resource-group scope. Both require an APIM publisher name and email. Check Flex availability in the target region and review the plan or Bicep what-if before deploying. The two implementations are alternative owners for a stack. [Terraform configuration](main.tf) · [Terraform input example](terraform.tfvars.example) · [Bicep instructions](bicep/README.md)

AzureRM 4.58 requires an explicit subscription ID for a real plan or apply. With Azure CLI authentication, select the intended subscription, then set `$env:ARM_SUBSCRIPTION_ID = (az account show --query id -o tsv)` in PowerShell or `export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)` in Bash. The credential-free mock tests run separately. [AzureRM v4 upgrade guide](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/guides/4.0-upgrade-guide)

The templates also accept `10.0` for a separately built .NET 10 application. Keep the default `11.0` for the example shipped here. Its project and test targets determine the framework used at build time.

## Migrating an existing classic app

An existing Y1 or Premium app needs a **side-by-side cutover**. Applying the new Terraform configuration over the existing state can plan removal of the old app, change its grants, and redirect the gateway. An incremental Bicep deployment can also update a live gateway or shared resource with the same name. [Microsoft migration guide](https://learn.microsoft.com/en-us/azure/azure-functions/migration/migrate-plan-consumption-to-flex)

1. Inventory the existing app settings, triggers, keys, host storage, identities, RBAC, custom domains, network access, monitoring and APIM policies. Retain the old app, its grants and the working gateway configuration for rollback.
2. Stage a separate stack using a distinct resource group and prefix. For Terraform, use separate state. Set `configure_api_backend=false` (Terraform) or `configureApiBackend=false` (Bicep) for this initial, separate deployment. This allows the new app's identity to acquire storage access before the gateway requests a host key. Publish the .NET 11 application to the new app.
3. Enable the new gateway backend configuration. Test the anonymous health route, the protected item routes, subscription behavior and telemetry. ARM copies the default host key into a secret APIM named value. After rotating the key, increment `function_key_revision` and apply the staged Terraform stack, or redeploy the Bicep template to refresh the named value. Setting the Terraform gateway flag back to false removes its managed API routes.
4. Switch the existing gateway or its traffic routing only after the checks pass. Verify traffic against the new app. If needed, route back to the old backend. Retire the old resources only after the agreed rollback window. Flex uses separate apps for this staging procedure. [Flex hosting and deployment](https://learn.microsoft.com/en-us/azure/azure-functions/flex-consumption-plan)

## Source

The [Azure Architecture Center article](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/serverless/web-app) describes the broader serverless web application pattern. This starter implements its HTTP API and gateway.
