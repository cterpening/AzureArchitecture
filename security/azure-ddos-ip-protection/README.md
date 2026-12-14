# Azure DDoS IP Protection

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #202 — Azure DDoS Protection Plan attached to a VNet to defend against volumetric and protocol attacks.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_network_ddos_protection_plan` | DDoS protection plan |
| `azurerm_virtual_network` | Protected VNet |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-ddosprotectionplan 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-ddosprotectionplan/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/azure-ddos-ip-protection/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/ddos-protection-plan 0.3.2](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/ddos-protection-plan/0.3.2/avm/res/network/ddos-protection-plan).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $96.77 | $2,943.55 | $35,322.58 |
| Including example usage | $97.23 | $2,957.35 | $35,488.18 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
