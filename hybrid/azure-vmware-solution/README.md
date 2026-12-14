# Azure VMware Solution (AVS)

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/).

Pattern #233 — Deploy an Azure VMware Solution private cloud with 3-node AV36 management cluster, a /22 management network block, and CAF-compliant tagging.

## Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_vmware_private_cloud` | AVS private cloud (AV36, 3-node cluster) |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## CAF Tags

| Tag | Default |
|---|---|
| Environment | dev |
| Workload | avs |
| ManagedBy | Terraform |
| Owner | platform-team |
| CostCenter | CC-001 |
| DataClassification | Internal |

## Notes

- AVS requires quota approval in the target region before deployment
- Provisioning takes ~4 hours in production
- The `/22` network block must not overlap with on-premises or Azure VNet ranges
- `internet_connection_enabled = false` enforces private-only egress by default
- SKU `av36` = 36-core Intel-based bare-metal hosts

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 2 mock plans run locally. The workload uses [avm-res-avs-privatecloud 0.13.1](https://registry.terraform.io/modules/Azure/avm-res-avs-privatecloud/azurerm/0.13.1). After initialization, run `python scripts/avm_terraform_plans.py hybrid/azure-vmware-solution/AVM_Terraform` from the repository root to check properties inside the published module. Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## AVM compatibility

**Bicep.** The published Bicep index has no matching workload module or scoped pattern for Microsoft.AVS/privateClouds.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $529.10 | $16,093.46 | $193,121.47 |
| Including example usage | $529.55 | $16,107.26 | $193,287.07 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
