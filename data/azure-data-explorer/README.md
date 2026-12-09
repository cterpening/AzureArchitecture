# Azure Data Explorer

Pattern #226 — Azure Data Explorer (ADX) cluster with telemetry database for high-throughput analytics.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_kusto_cluster` | ADX cluster (Dev No SLA SKU) |
| `azurerm_kusto_database` | Telemetry database (7d hot cache, 30d soft-delete) |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-kusto-cluster 0.3.0](https://registry.terraform.io/modules/Azure/avm-res-kusto-cluster/azurerm/0.3.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
