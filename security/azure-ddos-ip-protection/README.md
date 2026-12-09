# Azure DDoS IP Protection

Pattern #202 — Azure DDoS Protection Plan attached to a VNet to defend against volumetric and protocol attacks.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_network_ddos_protection_plan` | DDoS protection plan |
| `azurerm_virtual_network` | Protected VNet |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform init -backend=false
terraform validate
terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-ddosprotectionplan 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-ddosprotectionplan/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.
