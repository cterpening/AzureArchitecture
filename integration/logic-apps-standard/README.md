# Azure Logic Apps Standard (VNet Integrated)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [IBM MQ durable inbox](ibm-mq/) adds a stateful workflow that consumes a dedicated IBM MQ queue and archives receipts in Azure Blob Storage.

## Summary

Azure Logic Apps Standard (WS1 plan) with VNet integration, enabling workflow access to private resources without public IP exposure. Includes storage account, App Insights with workspace-based logging, and system-assigned identity for credential-less Azure service connections.

## Source

[Azure Logic Apps Standard overview](https://learn.microsoft.com/en-us/azure/logic-apps/logic-apps-overview#logic-app-concepts)

## Category

`integration`

## Status

`implemented`

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-logicapp-dev                                      │
│                                                                       │
│  VNet: vnet-logicapp-dev (10.40.0.0/16)                               │
│   └─ Subnet: snet-logicapp-dev (10.40.1.0/24)                        │
│       delegation: Microsoft.Web/serverFarms                           │
│                                                                       │
│  Logic App Standard: logic-logicapp-dev (WS1)                        │
│   ├─ VNet Integration → snet-logicapp-dev                            │
│   ├─ Identity: SystemAssigned                                         │
│   └─ App Insights: appi-logicapp-dev → log-logicapp-dev              │
└──────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| VNet | `vnet-{workload}-{env}` | 10.40.0.0/16 |
| Subnet | `snet-logicapp-{env}` | Delegated to Web/serverFarms |
| Storage Account | `st{workload}{env}` | Logic App backend storage |
| Log Analytics | `log-{workload}-{env}` | Workspace-based monitoring |
| App Insights | `appi-{workload}-{env}` | Workflow telemetry |
| App Service Plan | `plan-{workload}-{env}` | WS1 (Workflow Standard) |
| Logic App | `logic-{workload}-{env}` | Standard SKU, VNet-integrated |

## Logic Apps Standard vs Consumption

| Feature | Standard | Consumption |
|---|---|---|
| Hosting | Dedicated plan (WS1/2/3) | Serverless, multi-tenant |
| VNet integration | ✅ | ❌ |
| Stateful + Stateless | ✅ | Stateful only |
| Multiple workflows | ✅ per app | One per instance |
| Local development | ✅ VS Code extension | Limited |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- `Microsoft.Web` provider registered
- Logic App workflow code deployed via VS Code, CI/CD, or zip deploy

## Usage

### Terraform

```bash
cd integration/logic-apps-standard/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-logicapp-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=logicapp
```

## Customization

- Upgrade to `WS2` or `WS3` for higher throughput
- Add Private Endpoint for inbound traffic restriction
- Add `azurerm_role_assignment` for identity access to Service Bus, Storage, etc.
- Deploy workflow definitions via VS Code Azure Logic Apps extension or ARM template

## Operational Considerations

- Workflows are authored in VS Code (Azure Logic Apps Standard extension) or Portal
- VNet integration provides outbound private connectivity — inbound requires Private Endpoint
- Use stateless workflows for high-throughput, low-latency scenarios (no replay)
- Use stateful workflows for long-running, durable scenarios (with history)

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $5.76 | $175.16 | $2,101.96 |
| Including example usage | $6.22 | $189.20 | $2,270.37 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- WS1: ~\$0.027/vCore-hour (~\$20/month base) + storage + execution time
- Charged by vCores consumed, storage for workflow state, and connector operations
- Much more predictable than Consumption for high-volume integrations

## Security Considerations

- VNet integration provides private outbound access to backend services
- System-assigned identity enables credential-less connections
- `https_only = true` enforced
- Store secrets in Key Vault and reference via identity-based connection

## Known Gaps / Post-Deploy Steps

- The inline-order example is available for post-provision deployment. Author and publish business workflows separately.
- Private Endpoint for inbound not included — add for fully private deployment
- Connector credentials not pre-configured — set up via Logic App Designer

## Next Steps

- Deploy workflow definitions using VS Code Azure Logic Apps extension
- Add Private Endpoint for inbound traffic restriction
- Configure managed connectors for Service Bus, Storage, and HTTP services

## Windows workflow runtime

The deployed worker uses `FUNCTIONS_WORKER_RUNTIME=dotnet`. Terraform retains the documented Windows site example `WEBSITE_NODE_DEFAULT_VERSION=~18`. On December 9, a synthetic inline workflow passed all 15 checks on local hosts with Node 18 and 22. The same workflow failed on Node 24 because the in-process JavaScript worker rejected that major. Verify the candidate against representative workflows in an isolated Standard app before changing the estate. [Workflow, version matrix and test commands](examples/inline-order/README.md) · [Standard host settings](https://learn.microsoft.com/en-us/azure/logic-apps/edit-app-settings-host-settings)

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py integration/logic-apps-standard/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/web/site 0.24.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/web/site/0.24.1/avm/res/web/site). For a site without a private endpoint or an explicit access setting, the module selects Enabled for the site endpoint. Set publicNetworkAccess to Disabled when adding a private endpoint. Client certificates stay optional to configure, with Required mode if mutual TLS is enabled.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-web-site 0.25.1](https://registry.terraform.io/modules/Azure/avm-res-web-site/azurerm/0.25.1). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

The native AzureRM 5 host explicitly uses optional client certificates so existing webhook callers can continue to connect without presenting one. If the deployed host enforces mutual TLS, match its certificate policy before applying the upgrade. [Provider upgrade steps](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
