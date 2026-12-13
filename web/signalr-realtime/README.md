# Azure SignalR Service — Real-Time Web

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

This pattern deploys a fully managed real-time messaging architecture using Azure SignalR Service in Default mode, paired with a Linux Web App (Node.js 24 LTS) on a Basic B1 plan. It provides bi-directional, push-based communication over WebSockets, Server-Sent Events, or Long Polling, integrated with Application Insights and Log Analytics for full observability.

## Source

[Azure SignalR Service documentation](https://learn.microsoft.com/en-us/azure/azure-signalr/signalr-overview)

## Category

`web`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Azure SignalR Service (Standard S1)** — Fully managed real-time messaging hub operating in `Default` mode (stateful server connection model), handling client WebSocket connections and broadcast routing.
- **Azure Linux Web App (B1 Service Plan)** — Hosts the backend web application (Node.js 24 LTS) running the SignalR hub server, handling business logic and message dispatching.
- **Application Insights & Log Analytics Workspace** — Workspace-based telemetry capturing application metrics, traces, exceptions, and SignalR diagnostic connectivity/messaging logs.
- **Managed Identity** — System-assigned identities enabled on both SignalR Service and Web App for secure Azure resource access.

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Lifecycle and access control boundary |
| `azurerm_signalr_service` | Managed real-time WebSocket communication service (Standard S1) |
| `azurerm_service_plan` | Dedicated Linux B1 App Service hosting plan |
| `azurerm_linux_web_app` | Node.js 24 LTS application server hosting SignalR hubs |
| `azurerm_application_insights` | Workspace-based application performance monitoring |
| `azurerm_log_analytics_workspace` | Centralized log ingestion and analytics workspace |
| `azurerm_monitor_diagnostic_setting` | Diagnostic streaming for SignalR allLogs and allMetrics |

## Prerequisites

- Azure subscription with Contributor and User Access Administrator permissions
- Azure CLI >= 2.45.0 or Terraform >= 1.0 (AzureRM provider ~> 3.0)
- Registered resource providers: `Microsoft.SignalRService`, `Microsoft.Web`, `Microsoft.Insights`, `Microsoft.OperationalInsights`

## Usage

### Terraform

```bash
cd web/signalr-realtime/terraform
terraform init
terraform plan -var="project_name=myrealtime" -var="environment=dev"
terraform apply -var="project_name=myrealtime" -var="environment=dev"
```

### Bicep

```bash
cd web/signalr-realtime/bicep
az group create --name rg-myrealtime-dev --location eastus
az deployment group create \
  --resource-group rg-myrealtime-dev \
  --template-file main.bicep \
  --parameters projectName=myrealtime environment=dev
```

## Customization

- **Service Mode**: Change `service_mode` to `Serverless` if connecting Azure Functions directly via Azure SignalR bindings instead of a persistent Web App hub backend.
- **Capacity Scaling**: Increase `capacity` units in the SignalR SKU block (1 to 100 units) to support millions of concurrent client connections.
- **CORS Configuration**: Restrict `allowed_origins` from wildcard (`*`) to specific production domain origins.
- **Network Isolation**: Introduce private endpoints for Azure SignalR and VNet integration for the Web App to secure internal hub traffic.

## Operational Considerations

- **Default Mode Connections**: In Default mode, the backend App Service establishes a persistent pool of 5 server connections per hub per unit to Azure SignalR. Ensure the web app remains reachable.
- **Connection limits** — Standard S1 supports 1,000 concurrent connections per unit. The [first million counted messages per unit each day](https://azure.microsoft.com/en-us/pricing/details/signalr-service/) are included. Additional messages incur charges.
- **Auto-reconnection**: Implement client-side automatic reconnection policies (`withUrl().withAutomaticReconnect()`) to tolerate transient network renegotiations.

## Cost Considerations

For one continuously provisioned deployment in **East US 2** (the Terraform default), the estimate uses one Standard S1 SignalR unit and assumes one Linux B1 worker. Prices are USD retail as of December 13, 2026.

| Scope | Average day | Average month | Year |
|---|---:|---:|---:|
| Provisioned capacity | $2.02 | $61.38 | $736.57 |
| Capacity plus example messages and logs | $3.47 | $105.60 | $1,267.17 |

**Partial estimate.** The second row includes the first. It assumes 2 million counted messages each day and 10 GB of logs per month with the full 5 GB allowance available. Network transfer remains unpriced. See the [cost breakdown, missing inputs and import files](examples/cost-estimate/README.md) before budgeting.

## Security Considerations

- **Transport Security**: HTTPS and WSS are enforced end-to-end; `https_only = true` on the Web App.
- **System-Assigned Managed Identity**: Configured on both SignalR and Web App for future passwordless connection strings via Azure AD / Entra ID token credentials.
- **Telemetry & Secrets**: Connection strings should ideally be migrated to Azure Key Vault references with managed identity authorization.

## Known Gaps

- Azure Key Vault is not included in this minimal baseline pattern; connection string is injected directly via App Settings.
- VNet integration and Private Endpoints are omitted to provide a lightweight public baseline.

## Next Steps

- Integrate Azure Key Vault to store and rotate SignalR connection strings.
- Add VNet integration and private endpoints for end-to-end zero-trust networking.
- Configure autoscaling rules on SignalR Service and App Service Plan based on connection load.

## Runtime upgrade

Set `ARM_SUBSCRIPTION_ID` or configure an explicit subscription ID for AzureRM 4. Review the plan and test deployed code and dependencies on Node.js 24 before switching traffic.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py web/signalr-realtime/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.
