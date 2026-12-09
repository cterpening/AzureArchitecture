# Azure Bot Service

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
# Create AAD app registration
az ad app create --display-name "MyBot" --sign-in-audience AzureADMultipleOrgs
# Note the appId — use it as microsoft_app_id
```

## Usage

### Terraform

```bash
cd ai-ml/azure-bot-service
terraform init
terraform plan -var-file=terraform.tfvars.example -var="microsoft_app_id=<your-app-id>"
terraform apply -var-file=terraform.tfvars.example -var="microsoft_app_id=<your-app-id>"
```

## Customization

- Add `azurerm_bot_channel_ms_teams` for Microsoft Teams channel
- Add `azurerm_bot_channel_slack` for Slack integration
- Upgrade to `S1` SKU for unlimited messages and SLA
- Connect to Azure OpenAI via bot backend for conversational AI

## Cost Considerations

- F0: Free (10,000 messages/month, Teams only)
- S1: ~\$0.50/1,000 messages (all channels)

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

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.BotService/botServices.
