# Azure Logic Apps Enterprise Integration

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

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
cd integration/logic-apps-enterprise/terraform
terraform init
terraform plan -var="project_name=mylogic" -var="environment=dev"
terraform apply -var="project_name=mylogic" -var="environment=dev"
```

## Usage — Bicep

Run this example from the starter folder containing this README.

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

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.94 | $484.98 | $5,819.71 |
| Including example usage | $16.41 | $499.01 | $5,988.11 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Logic Apps Standard WS1: ~$148/month
- Service Bus Standard: $10/month base + $0.80/million operations
- Integration Account Basic: ~$30/month

## Known Gaps

- Logic App workflow definitions (JSON) not included — deploy via VS Code Logic Apps extension
- EDI schemas and maps not uploaded to Integration Account
- ISE (Integration Service Environment) not included — Standard plan replaces ISE

## Windows workflow runtime

The deployed worker uses `FUNCTIONS_WORKER_RUNTIME=dotnet`. Terraform retains the documented Windows site example `WEBSITE_NODE_DEFAULT_VERSION=~18`. On December 9, a synthetic inline workflow passed all 15 checks on local hosts with Node 18 and 22. The same workflow failed on Node 24 because the in-process JavaScript worker rejected that major. Verify the candidate against representative workflows in an isolated Standard app before changing the estate. [Workflow, version matrix and test commands](../logic-apps-standard/examples/inline-order/README.md) · [Standard host settings](https://learn.microsoft.com/en-us/azure/logic-apps/edit-app-settings-host-settings)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/logic-apps-enterprise/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

The native AzureRM 5 host explicitly uses optional client certificates so existing webhook callers can continue to connect without presenting one. If the deployed host enforces mutual TLS, match its certificate policy before applying the upgrade. [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
