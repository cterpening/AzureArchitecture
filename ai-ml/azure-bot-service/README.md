# Azure Bot Service

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

## Summary

Azure Bot Service (Bot Channels Registration, F0 SKU) for connecting a conversational bot to channels (Teams, Webchat, Slack, etc.). Includes App Insights with workspace-based telemetry for bot conversation logging. Requires a pre-created Azure AD app registration (`microsoft_app_id`).

## Source

[Azure Bot Service overview](https://learn.microsoft.com/en-us/azure/bot-service/bot-overview?view=azure-bot-service-4.0)

## Category

`ai-ml`

## Status

`implemented`

## Architecture Overview

```
┌───────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-bot-dev                                        │
│                                                                    │
│  Bot Service: bot-bot-dev (F0, global)                             │
│   ├─ Microsoft App ID: <Azure AD app registration>                │
│   ├─ Endpoint: https://placeholder.../api/messages               │
│   ├─ App Insights: appi-bot-dev → log-bot-dev                    │
│   └─ Channels (add post-deploy):                                  │
│       ├─ Microsoft Teams                                           │
│       ├─ Web Chat                                                  │
│       └─ Slack, Telegram, etc.                                    │
└───────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Bot Service | `bot-{workload}-{env}` | F0 SKU, global location |
| Log Analytics | `log-{workload}-{env}` | Workspace for telemetry |
| App Insights | `appi-{workload}-{env}` | Bot conversation telemetry |

## Bot Channels Registration vs Azure Bot

| | Bot Channels Registration | Azure Bot (new) |
|---|---|---|
| Resource type | `Microsoft.BotService/botServices` | Same |
| Kind | `registration` | `azurebot` |
| App ID | Required (pre-created AAD app) | Created automatically |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Pre-created Azure AD app registration (provides `microsoft_app_id`)
- Bot backend code (Azure Function, App Service, or local) listening at `endpoint`

## Post-Deploy: Register Azure AD App

```bash
# Register a single-tenant app for a new bot.
az ad app create --display-name "MyBot" --sign-in-audience AzureADMyOrg
# Set microsoft_app_id to the appId and microsoft_app_tenant_id to the home tenant.
```

## Usage

### Terraform

```bash
cd ai-ml/azure-bot-service/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example -var="microsoft_app_id=<your-app-id>"
terraform apply -var-file=terraform.tfvars.example -var="microsoft_app_id=<your-app-id>"
```

## Customization

- Add `azurerm_bot_channel_ms_teams` for Microsoft Teams channel
- Add `azurerm_bot_channel_slack` for Slack integration
- Consider `S1` if monthly Premium channel traffic will exceed the F0 allowance.
- Connect to Azure OpenAI via bot backend for conversational AI

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Log ingestion only · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Log ingestion only | $0.45 | $13.80 | $165.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


[Azure AI Bot Service pricing](https://azure.microsoft.com/en-us/pricing/details/bot-services/) includes unlimited Standard channel messages on both F0 and S1. The default F0 plan also includes 10,000 Premium channel messages per month. S1 bills Premium channel traffic per 1,000 messages. Estimate Direct Line and Web Chat traffic separately from Standard channels such as Teams. Budget for bot hosting and any AI calls separately from the log example above.

## Security Considerations

- Bot framework uses OAuth2 for user authentication flows
- Microsoft App secret stored in Key Vault — never in tfvars
- App Insights captures conversation data — comply with data residency requirements
- Use Managed Identity for bot-to-service authentication in backend code

## Known Gaps / Post-Deploy Steps

- Microsoft App registration must be created separately (pre-requisite)
- Bot messaging endpoint is a placeholder — update to real backend URL
- Channel configurations (Teams, Slack) not included — add post-deploy
- Bot backend code not included — deploy separately (Functions or App Service)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-botservice-botservice 0.7.0](https://registry.terraform.io/modules/Azure/avm-res-botservice-botservice/azurerm/0.7.0). The global Bot Service registration uses the bot kind and disables module usage telemetry. Enabling usage telemetry would require a regional deployment.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. For the existing multi-tenant registration, omit `microsoft_app_tenant_id`. Supplying the app’s home tenant selects single-tenant mode. Changing a registration’s app type forces replacement. New multi-tenant bots are no longer supported. [Azure Bot registration](https://learn.microsoft.com/azure/bot-service/bot-service-quickstart-registration) [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.BotService/botServices.
