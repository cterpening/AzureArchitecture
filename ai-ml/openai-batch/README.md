# Azure OpenAI Batch API

## Summary
Azure OpenAI Cognitive Services account (S0 SKU) with supporting Blob Storage containers for batch job input/output. Enables large-scale, asynchronous batch inference workloads at lower cost than online endpoints.

## Source
[Azure OpenAI Batch overview](https://learn.microsoft.com/en-us/azure/ai-services/openai/how-to/batch)

## Category
ai-ml

## Status
✅ implemented

## Architecture Overview
An Azure OpenAI account is provisioned with a system-assigned managed identity. Two blob containers (`batch-input`, `batch-output`) provide staging areas for JSONL batch files. Diagnostic settings capture Audit and RequestResponse logs to Log Analytics.

## Deployed Resources
| Resource | Description |
|---|---|
| `azurerm_cognitive_account` | Azure OpenAI account (S0) |
| `azurerm_storage_account` | Batch I/O staging storage |
| `azurerm_storage_container` (×2) | batch-input, batch-output containers |
| `azurerm_log_analytics_workspace` | Centralised logging |
| `azurerm_monitor_diagnostic_setting` | OpenAI diagnostics |

## Prerequisites
- Terraform ≥ 1.3 / Azure CLI with Bicep
- Approved Azure OpenAI access in the target subscription

## Usage
```bash
cd ai-ml/openai-batch
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform validate && terraform plan
```

## Customisation
- Add model deployments via `azurerm_cognitive_deployment` after account creation
- Restrict public network access and add private endpoint for production
- Enable customer-managed keys on the storage account
