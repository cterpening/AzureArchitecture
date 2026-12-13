# Pattern #99 — Finance Payment Fraud Detection

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deploys a **real-time payment fraud detection pipeline** using Azure Event Hubs for payment transaction ingestion, Azure Stream Analytics for velocity-based anomaly detection, and Azure Storage for fraud alert archival. Key Vault provides secure secret management for this confidential financial workload.

## Resources Deployed

| Resource | Name Pattern | Purpose |
|---|---|---|
| Resource Group | `rg-<project>-<suffix>` | Logical container |
| Log Analytics Workspace | `log-<project>-<suffix>` | Centralised monitoring |
| Event Hubs Namespace | `evhns-<project>-<suffix>` | Standard tier, 2 TU capacity |
| Event Hub | `payment-transactions` | 8-partition high-throughput hub |
| Stream Analytics Job | `asa-<project>-<suffix>` | Real-time fraud detection query |
| Storage Account | `st<project><suffix>` | Fraud alert output store |
| Storage Container | `fraud-alerts` | Private container for alerts |
| Key Vault | `kv-<project>-<suffix>` | Secret & key management |
| Diagnostic Setting | `diag-asa-<suffix>` | Log/metric forwarding |

## Prerequisites

- Azure subscription with Contributor access
- Resource providers `Microsoft.EventHub`, `Microsoft.StreamAnalytics`, `Microsoft.KeyVault` registered
- Terraform >= 1.3 or Azure CLI / Bicep toolchain

## Usage — Terraform

```hcl
module "fraud_detection" {
  source          = "./industry/finance-payment-fraud/terraform"
  project_name    = "frauddetect"
  environment     = "prod"
  location        = "eastus"
  streaming_units = 6
  owner           = "fintech-team"
  cost_center     = "CC-4001"
}
```

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var="project_name=frauddetect" -var="owner=fintech-team" -var="cost_center=CC-4001"
terraform -chdir=terraform apply
```

## Usage — Bicep

```bash
az group create --name rg-frauddetect-prod --location eastus
az deployment group create \
  --resource-group rg-frauddetect-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=frauddetect owner=fintech-team costCenter=CC-4001
```

## Variables

| Name | Type | Default | Description |
|---|---|---|---|
| `project_name` | string | — | Project name (max 14, lowercase alphanumeric) |
| `environment` | string | `dev` | Environment (dev/staging/prod) |
| `location` | string | `eastus` | Azure region |
| `streaming_units` | number | `6` | Stream Analytics streaming units |
| `log_retention_days` | number | `30` | Log Analytics retention (days) |
| `owner` | string | — | Owner tag value |
| `cost_center` | string | — | Cost centre tag value |
| `tags` | map(string) | `{}` | Additional tags |

## Outputs

| Name | Description |
|---|---|
| `resource_group_name` | Resource group name |
| `stream_analytics_job_name` | Stream Analytics job name |
| `eventhub_namespace_name` | Event Hubs namespace name |
| `storage_account_name` | Storage account name |
| `log_analytics_workspace_id` | Log Analytics workspace resource ID |

## Fraud Detection Query

The default query detects high-velocity transactions using a 5-minute tumbling window:
- **Count threshold**: >5 transactions from the same `AccountId`
- **Amount threshold**: >$10,000 total in the window

Customise the query by modifying `transformation_query` in `terraform/main.tf` or the `query` property in the Bicep template. Stream Analytics supports SAQL (Stream Analytics Query Language) with temporal windowing functions.

## Security Notes

- Data Classification tag set to **Confidential** — financial transaction data
- Key Vault has purge protection enabled and 90-day soft-delete retention
- Key Vault uses RBAC authorization (not legacy access policies)
- Storage blob public access disabled, TLS 1.2 minimum enforced

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-eventhub-namespace 0.2.0](https://registry.terraform.io/modules/Azure/avm-res-eventhub-namespace/azurerm/0.2.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py industry/finance-payment-fraud/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/event-hub/namespace 0.15.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/event-hub/namespace/0.15.3/avm/res/event-hub/namespace). For an unspecified namespace setting the module selects TLS 1.2, requests zone redundancy where Azure supports it, and retains the default public endpoint. The Kafka endpoint follows the namespace tier.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $17.28 | $525.60 | $6,307.20 |
| Including example usage | $17.74 | $539.66 | $6,475.97 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
