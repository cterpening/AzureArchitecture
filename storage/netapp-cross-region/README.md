# Azure NetApp Files Cross-Region Replication

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #256 — Deploy ANF accounts and Premium capacity pools in two regions for cross-region replication (CRR) of NFS volumes.

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` × 2 | Primary and secondary region containers |
| `azurerm_netapp_account` × 2 | ANF accounts in each region |
| `azurerm_netapp_pool` × 2 | Premium 4 TiB capacity pools |

## Notes
- The [regional SMB recovery companion](enterprise-share/README.md) creates source and replica volumes on two existing AD-connected Premium pools. It includes a DFS Namespace client cutover and failback workflow with file-content and ACL checks.
- Premium tier: < 1 ms latency, 64 MiB/s per TiB throughput
- Cross-region replication schedules are every 10 minutes, hourly or daily. Measure actual replication lag to establish the recovery point.

## Terraform pool metrics

With monitoring enabled, Terraform exports supported metrics from both capacity pools to the primary Log Analytics workspace. The exported pool metrics include provisioned capacity. Set `enable_monitoring = false` to omit both diagnostic settings and the workspace. [Microsoft capacity pool metrics](https://learn.microsoft.com/azure/azure-monitor/reference/supported-metrics/microsoft-netapp-netappaccounts-capacitypools-metrics)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 4 mock plans run locally. The workload uses [avm-res-netapp-netappaccount 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-netapp-netappaccount/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py storage/netapp-cross-region/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/net-app/net-app-account 0.12.5](https://github.com/Azure/bicep-registry-modules/tree/avm/res/net-app/net-app-account/0.12.5/avm/res/net-app/net-app-account).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $79.23 | $2,410.00 | $28,920.05 |
| Including example usage | $79.69 | $2,423.80 | $29,085.65 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
