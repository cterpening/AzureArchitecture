# Azure Data Explorer

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #226 — Azure Data Explorer (ADX) cluster with telemetry database for high-throughput analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kusto_cluster` | ADX cluster (Dev No SLA SKU) |
| `azurerm_kusto_database` | Telemetry database (7d hot cache, 30d soft-delete) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-kusto-cluster 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-kusto-cluster/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py data/azure-data-explorer/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/kusto/cluster 0.11.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/kusto/cluster/0.11.1/avm/res/kusto/cluster). When unspecified, the cluster uses IPv4, engine V3 and auto-stop when inactive. Optimized autoscale and purge are disabled.

## Terraform provider upgrade

This starter pins AzureRM 5.16.0. Diagnostic settings retain `AllMetrics` through `enabled_metric`. [Upgrade an existing installation](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)
