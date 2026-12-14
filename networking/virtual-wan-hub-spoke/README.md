# Virtual WAN Hub-and-Spoke at Scale

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Enterprise-scale hub-and-spoke network topology using Azure Virtual WAN Standard tier. Provides any-to-any connectivity between spoke VNets and branches without manual route management, with optional Azure Firewall for inter-spoke traffic inspection.

## Source

[Azure Virtual WAN overview](https://learn.microsoft.com/en-us/azure/virtual-wan/virtual-wan-about)

## Category

`networking`

## Implementation Status

✅ Implemented — Terraform + Bicep

## Architecture Overview

- **Virtual WAN** (Standard) — global network fabric with branch-to-branch routing
- **Virtual Hub** — regional hub with /23 address space, default route table
- **Spoke VNets** — workload-A and workload-B connected via hub connections
- **Azure Firewall** (optional) — `AZFW_Hub` SKU for east-west traffic inspection

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_virtual_wan` | Global WAN fabric |
| `azurerm_virtual_hub` | Regional hub with routing |
| `azurerm_virtual_hub_connection` × 2 | Spoke peering connections |
| `azurerm_virtual_network` × 2 | Workload spoke VNets |
| `azurerm_firewall` (optional) | Hub-based firewall |
| `azurerm_log_analytics_workspace` | Diagnostics |

## Prerequisites

- Azure subscription with networking quotas
- Terraform >= 1.0, AzureRM provider ~> 3.0
- Non-overlapping CIDR ranges for hub and spokes

## Usage

```bash
cd networking/virtual-wan-hub-spoke
terraform -chdir=terraform init
terraform -chdir=terraform apply -var="project_name=myproj" -var="environment=dev"
```

With firewall:

```bash
terraform -chdir=terraform apply -var="project_name=myproj" -var="deploy_firewall=true"
```

## Network Design

| Component | CIDR | Notes |
|---|---|---|
| Hub | 10.0.0.0/23 | Minimum /23 for vWAN hub |
| Workload-A spoke | 10.1.0.0/24 | — |
| Workload-B spoke | 10.2.0.0/24 | — |

## Customization

- Add secondary hub in another region for global connectivity
- Configure custom route tables for workload isolation
- Add VPN Gateway or ExpressRoute gateway to the hub for on-premises connectivity

## Operational Considerations

- vWAN Standard supports up to 1000 VNet connections per hub
- Route table labels propagate routes automatically to all connected VNets
- Hub deployment takes 5–10 minutes

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $6.00 | $182.50 | $2,190.00 |
| Including example usage | $6.45 | $196.30 | $2,355.60 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- vWAN infrastructure unit: ~$1.25/hour per hub
- VNet connections billed per GB processed
- Azure Firewall adds significant cost (~$1.25/hour + data processing)

## Security Considerations

- Enable Azure Firewall for east-west traffic inspection between spokes
- Use Azure Firewall Policy for centralized rule management
- All spoke connections use `enableInternetSecurity: true`

## Known Gaps

- VPN/ExpressRoute gateways not included in this baseline
- Firewall Policy not configured — required before Firewall can filter traffic

## Next Steps

- Add `azurerm_virtual_hub_gateway` for VPN or ExpressRoute connectivity
- Configure Azure Firewall Policy with network and application rules
- Add secondary hub for multi-region active-active topology

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 3 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-virtual-wan 0.18.2](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-virtual-wan/azurerm/0.18.2). After initialization, run `python scripts/avm_terraform_plans.py networking/virtual-wan-hub-spoke/AVM_Terraform` from the repository root to check properties inside the published module. When both firewall deployment and monitoring are enabled, this variant also sends firewall diagnostics to the workspace. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/virtual-wan-hub-spoke/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-wan 0.4.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-wan/0.4.3/avm/res/network/virtual-wan). Virtual WAN uses branch-to-branch connectivity when the original omits this setting.
