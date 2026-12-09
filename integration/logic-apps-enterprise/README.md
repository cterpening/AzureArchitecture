# Azure Logic Apps Enterprise Integration

## Summary

Implements the [Azure Logic Apps Enterprise Integration](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-enterprise-integration-overview) pattern — Logic Apps Standard (workflow service) with Service Bus topics for event-driven orchestration, Integration Account for B2B/EDI/XML scenarios, and managed identity RBAC for Service Bus access.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/enterprise-integration/basic-enterprise-integration>
- **Article Title**: Basic enterprise integration on Azure

## Category

`integration`

## Status

✅ implemented

## Architecture Overview

- **Logic Apps Standard** — Windows WS1 App Service Plan, managed identity, workflow-app kind
- **Service Bus Standard** — `orders` and `notifications` topics; `fulfillment` subscription on orders
- **Integration Account (Basic SKU)** — B2B partner management, EDI schemas, XML maps
- **Storage Account** — Logic Apps Standard workflow state and execution history
- **Application Insights + Log Analytics** — workflow telemetry and Service Bus operational logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Logic App Standard | `logic-<project>-<env>-<suffix>` | Windows WS1 |
| App Service Plan | `asp-logic-<project>-<env>-<suffix>` | WS1 (WorkflowStandard) |
| Storage Account | `stlogic<project><suffix>` | Workflow state store |
| Service Bus Namespace | `sb-<project>-<env>-<suffix>` | Standard SKU |
| Topic: orders | `orders` | 14-day TTL |
| Topic: notifications | `notifications` | 14-day TTL |
| Subscription: fulfillment | `fulfillment` | 10 max deliveries |
| Integration Account | `ia-<project>-<env>-<suffix>` | Basic SKU |
| Application Insights | `appi-<project>-<env>-<suffix>` | |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- `Microsoft.Logic`, `Microsoft.ServiceBus`, `Microsoft.Web`, `Microsoft.Storage` providers registered

## Usage — Terraform

```bash
cd integration/logic-apps-enterprise
terraform init
terraform plan -var="project_name=mylogic" -var="environment=dev"
terraform apply -var="project_name=mylogic" -var="environment=dev"
```

## Usage — Bicep

```bash
az group create --name rg-mylogic-dev --location eastus
az deployment group create \
  --resource-group rg-mylogic-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=mylogic environment=dev
```

## Security Considerations

- Logic Apps Standard uses system-assigned managed identity
- RBAC: `Azure Service Bus Data Sender` + `Azure Service Bus Data Receiver` on namespace
- No connection string exposed in app settings — RBAC-based access
- TLS 1.2 minimum on storage

## Cost Considerations

- Logic Apps Standard WS1: ~$148/month
- Service Bus Standard: $10/month base + $0.80/million operations
- Integration Account Basic: ~$30/month

## Known Gaps

- Logic App workflow definitions (JSON) not included — deploy via VS Code Logic Apps extension
- EDI schemas and maps not uploaded to Integration Account
- ISE (Integration Service Environment) not included — Standard plan replaces ISE

## Windows workflow runtime

The deployed Standard workflow host uses `FUNCTIONS_WORKER_RUNTIME=dotnet`, as required by Microsoft. The Windows Node major is a separate site setting. Terraform retains `WEBSITE_NODE_DEFAULT_VERSION=~18`, the example in the workflow-specific settings reference. A newer major for this workflow host and its inline JavaScript actions has not been verified. Test representative workflows on a separate Standard app before changing that setting in an existing estate. [Standard workflow settings](https://learn.microsoft.com/en-us/azure/logic-apps/edit-app-settings-host-settings) · [Inline JavaScript action](https://learn.microsoft.com/en-us/azure/logic-apps/add-run-javascript)
