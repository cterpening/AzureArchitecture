# Azure API Management Internal VNet

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

For public WAF routing, private API scopes and a private workload with credential and network-boundary tests, see [Protect public and internal APIs](protected-api/README.md).

Pattern #249 — Deploy APIM in Internal VNet mode, exposing the gateway only within a private subnet (no public endpoint).

## Resources
| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container |
| `azurerm_virtual_network` | Private VNet |
| `azurerm_subnet` | APIM dedicated subnet |
| `azurerm_api_management` | APIM Developer, `virtual_network_type = "Internal"` |

## Notes
- Internal mode: gateway accessible only within VNet or ExpressRoute/VPN
- Developer SKU used for validation — use Premium for multi-region APIM
- Requires APIM subnet to have NSG with required rules pre-applied

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-apimanagement-service 0.10.0](https://registry.terraform.io/modules/Azure/avm-res-apimanagement-service/azurerm/0.10.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/apim-internal-vnet/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/api-management/service 0.16.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/api-management/service/0.16.0/avm/res/api-management/service). The module sets the minimum management API version to 2021-08-01 unless configured otherwise. It retains the developer portal on supported SKUs, the original gateway networking, and Azure's service-managed TLS cipher configuration.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.58 | $48.03 | $576.41 |
| Including example usage | $2.03 | $61.83 | $742.01 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
