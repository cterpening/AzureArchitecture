# Azure NetApp Files Cross-Region Replication

Pattern #256 — Deploy ANF accounts and Premium capacity pools in two regions for cross-region replication (CRR) of NFS volumes.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` × 2 | Primary and secondary region containers |
| `azurerm_netapp_account` × 2 | ANF accounts in each region |
| `azurerm_netapp_pool` × 2 | Premium 4 TiB capacity pools |

## Notes
- CRR volumes (azurerm_netapp_volume with `data_protection_replication`) added post-deployment
- Premium tier: < 1 ms latency, 64 MiB/s per TiB throughput
- CRR supports async replication (10/30/60 min RPO options)

## Terraform pool metrics

With monitoring enabled, Terraform exports supported metrics from both capacity pools to the primary Log Analytics workspace. The exported pool metrics include provisioned capacity. Set `enable_monitoring = false` to omit both diagnostic settings and the workspace. [Microsoft capacity pool metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-netapp-netappaccounts-capacitypools-metrics)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 4 mock plans run locally. The workload uses [avm-res-netapp-netappaccount 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-netapp-netappaccount/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
