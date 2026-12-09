# Azure OpenAI with APIM Token Throttling

## Summary

Implements the [Azure OpenAI with API Management](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-architecture) gateway pattern — Azure API Management acts as a secure gateway to Azure OpenAI with per-subscription token throttling (TPM), API key management via Key Vault, and full diagnostic logging to Log Analytics.

## Source

- **Browse URL**: <https://learn.microsoft.com/en-us/azure/architecture/browse/>
- **Article URL**: <https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/azure-openai-architecture>
- **Article Title**: Azure OpenAI architecture

## Category

`ai-ml`

## Status

✅ implemented

## Architecture Overview

- **Azure OpenAI (S0)** — GPT-4 deployment (0613) at 30K TPM capacity; custom subdomain for APIM service URL
- **API Management** (Developer SKU) — gateway with managed identity, OpenAI API proxied at `/openai`
- **Rate-limit policy** — 60 calls/min per subscription
- **Token throttling policy** — `azure-openai-token-limit` at 10,000 tokens/minute per subscription with remaining token header
- **Key Vault** — stores OpenAI API key; APIM accesses it via named value + managed identity
- **Application Insights + Log Analytics** — APIM GatewayLogs and OpenAI audit logs

## Deployed Resources

| Resource | CAF Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-<project>-<env>-<suffix>` | |
| Azure OpenAI | `oai-<project>-<env>-<suffix>` | gpt-4o 2024-11-20, S0 account |
| API Management | `apim-<project>-<env>-<suffix>` | Developer_1 SKU |
| Key Vault | `kv-<project>-<suffix>` | Stores OpenAI key |
| Application Insights | `appi-<project>-<env>-<suffix>` | |
| Log Analytics | `log-<project>-<env>-<suffix>` | PerGB2018 |

## Prerequisites

- Terraform ≥ 1.0, Azure CLI ≥ 2.50
- Azure OpenAI access approved for the subscription
- `Microsoft.CognitiveServices`, `Microsoft.ApiManagement`, `Microsoft.KeyVault` providers registered

## Usage — Terraform

```bash
cd ai-ml/openai-apim-gateway
terraform init
terraform plan -var="project_name=myoai" -var="environment=dev"
terraform apply -var="project_name=myoai" -var="environment=dev"
```

## Usage — Bicep

```bash
az group create --name rg-myoai-dev --location eastus
az deployment group create \
  --resource-group rg-myoai-dev \
  --template-file bicep/main.bicep \
  --parameters projectName=myoai environment=dev
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `apim_sku` | `Developer_1` | Use `Standard_1` for production |
| `openai_capacity_tpm` | `30` | GPT-4 capacity (×1K TPM) |
| `token_limit_per_minute` | `10000` | Per-subscription token throttle |

## Security Considerations

- API key never exposed to callers — APIM injects from Key Vault named value
- APIM managed identity has `Key Vault Secrets User` on the vault
- OpenAI API key stored as Key Vault secret, not in config
- GatewayLogs enable full request/response audit trail

## Cost Considerations

- APIM Developer: ~$50/month (not for production SLA)
- APIM Standard: ~$700/month (SLA-backed)
- Azure OpenAI GPT-4: ~$0.03/1K input tokens + $0.06/1K output tokens
- Key Vault: ~$0.03/10,000 operations

## Known Gaps

- Load balancing across multiple OpenAI endpoints not configured (for PTU + PAYG hybrid)
- APIM subscription key not enforced — add `validate-jwt` or subscription requirement
- Private endpoint for APIM and OpenAI not configured
