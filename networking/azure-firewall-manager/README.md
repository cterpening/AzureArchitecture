# Azure Firewall Manager

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

Pattern #201 — Centralized Azure Firewall policy management with Premium tier, threat intelligence, and Log Analytics integration.

## Resources Deployed

| Resource | Description |
|---|---|
| `azurerm_firewall_policy` | Premium-tier firewall policy with threat intel |
| `azurerm_log_analytics_workspace` | Centralized diagnostics |

## Usage

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

## Tags

All resources follow CAF tagging: `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-firewallpolicy 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-firewallpolicy/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/azure-firewall-manager/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/firewall-policy 0.4.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/firewall-policy/0.4.0/avm/res/network/firewall-policy). Firewall threat intelligence defaults to Alert with an empty allowlist. For enabled Firewall Insights the module uses 365-day retention unless the starter specifies another value.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $8.22 | $250.00 | $2,999.95 |
| Including example usage | $8.67 | $263.80 | $3,165.55 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
