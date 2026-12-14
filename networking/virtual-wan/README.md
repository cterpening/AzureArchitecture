# Azure Virtual WAN — Hub-Spoke with vWAN

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

For separate operational and IT department routes, self-hosted inspection and direct branch-to-IT traffic, see [Department-specific Virtual WAN routing](department-routing/README.md).

For four hubs across two regions, dedicated primary/backup ExpressRoute connections and local inspection tiers, see [Multiple Virtual WAN hubs per region](massive-scale/).

## Summary
This pattern deploys an Azure Virtual WAN with a Standard-tier hub, VPN Gateway, optional ExpressRoute Gateway, and two spoke virtual networks connected to the hub. It implements the Microsoft Azure Architecture Center hub-spoke-vWAN reference architecture, providing fully managed transit routing between spokes and into on-premises networks.

## Source
- Architecture Reference: https://learn.microsoft.com/en-us/azure/architecture/networking/hub-spoke-vwan-architecture
- Implementation Status: Implemented

## Classification
- Category: networking
- Solution Slug: `virtual-wan`
- Tags: virtual-wan, hub-spoke, vpn, expressroute, networking, terraform, caf

## Architecture Overview

Virtual WAN simplifies hub-spoke networking by offloading transit routing to the Microsoft-managed backbone:

- **Virtual WAN (Standard)**: Global network fabric — supports any-to-any transit between branches, spokes, and hubs
- **Virtual Hub**: Regional hub providing managed routing; replaces manually peered hub VNets
- **VPN Gateway**: Always-deployed site-to-site gateway attached to the hub
- **ExpressRoute Gateway**: Optional managed gateway for private circuit peering
- **Spoke VNets**: Workload networks connected to the hub via `azurerm_virtual_hub_connection`
- **Log Analytics + Diagnostics**: Hub diagnostic logs routed to Log Analytics for traffic visibility

## Deployed Azure Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-virtual-wan-<env>` | Container for all resources |
| User Assigned Identity | `id-virtual-wan-<env>` | CAF-compliant managed identity |
| Virtual WAN | `vwan-virtual-wan-<env>` | Standard tier |
| Virtual Hub | `vhub-virtual-wan-<env>` | Managed hub with `10.0.0.0/23` prefix |
| VPN Gateway | `vpngw-virtual-wan-<env>` | Always deployed |
| ExpressRoute Gateway | `ergw-virtual-wan-<env>` | Optional (`enable_expressroute_gateway = true`) |
| Spoke VNet 1 | `vnet-spoke1-<env>` | `10.10.0.0/16` default |
| Spoke VNet 2 | `vnet-spoke2-<env>` | `10.20.0.0/16` default |
| Hub Connection (spoke1) | `conn-spoke1` | Attaches spoke1 to hub |
| Hub Connection (spoke2) | `conn-spoke2` | Attaches spoke2 to hub |
| Log Analytics Workspace | `log-virtual-wan-<env>` | Diagnostic sink |
| Terraform diagnostic setting | `diag-vhub` | VPN gateway diagnostic logs and exportable metrics |

## Prerequisites
- Azure subscription with Contributor or Network Contributor permissions
- Terraform >= 1.5.0
- Non-overlapping address spaces for hub prefix and both spoke VNets
- If enabling ExpressRoute Gateway: an active ExpressRoute circuit available for connection

## Variables

| Variable | Default | Description |
|---|---|---|
| `location` | `eastus` | Azure region |
| `hub_address_prefix` | `10.0.0.0/23` | Virtual Hub address prefix (min /23) |
| `spoke1_address_space` | `10.10.0.0/16` | Spoke 1 address space |
| `spoke2_address_space` | `10.20.0.0/16` | Spoke 2 address space |
| `enable_expressroute_gateway` | `false` | Deploy ExpressRoute Gateway |
| `environment` | `prod` | Environment tag value |
| `workload` | `virtual-wan` | Workload tag value |
| `owner` | `network-team@example.com` | Owner tag |
| `cost_center` | `CC-NET-001` | Cost center tag |

## Deployment

```bash
cd networking/virtual-wan/terraform
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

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

- **VPN Gateway**: ~$140–280/month depending on scale units and active connections
- **Virtual Hub**: Hourly charge per hub (~$1.25/hour = ~$900/month) plus data processing
- **ExpressRoute Gateway** (if enabled): Additional ~$110–550/month depending on scale units
- Spoke VNet connections to the hub incur per-GB data processing charges
- Use `enable_expressroute_gateway = false` (default) unless an active ER circuit is available

## Known Gaps
- VPN site-to-site connections (`azurerm_vpn_site`, `azurerm_vpn_gateway_connection`) not deployed — add after configuring on-premises VPN device
- ExpressRoute circuit connection (`azurerm_express_route_connection`) not deployed — add after circuit is provisioned
- Spoke subnets not created — add `azurerm_subnet` blocks inside spoke VNets after spoke workload design is finalized
- No Azure Firewall in hub — for egress inspection, add `azurerm_firewall` with `azurerm_virtual_hub_routing_intent`
- No budget alert — add `azurerm_consumption_budget_resource_group` for cost governance

## Next Steps
- Add VPN sites and connections for on-premises branch connectivity
- Enable ExpressRoute Gateway and connect an active circuit for private WAN connectivity
- Add spoke subnets and workload resources
- Introduce `azurerm_virtual_hub_routing_intent` with Azure Firewall for centralized traffic inspection
- Add NSGs to spoke workload subnets

## Terraform monitoring upgrade

Terraform now sends VPN gateway telemetry to the monitoring workspace. Retargeting an existing hub setting can plan replacement. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Bicep deployment

Run this example from the starter folder containing this README.

Use the [Bicep entry point](bicep/main.bicep) in a dedicated resource group. The Standard WAN, regional hub, VPN gateway and two VNet connections deploy by default. `enableExpressRouteGateway` adds a billable hub ExpressRoute gateway. `enableMonitoring=false` omits its workspace, monitoring identity and VPN diagnostics. Connect a branch site or an existing circuit separately. Preview with `az deployment group what-if --resource-group <group> --template-file bicep/main.bicep`. For the local contract run `python bicep/tests/validate.py --bicep <cli>` from this folder.

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-ptn-alz-connectivity-virtual-wan 0.18.2](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-virtual-wan/azurerm/0.18.2). After initialization, run `python scripts/avm_terraform_plans.py networking/virtual-wan/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/virtual-wan/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-wan 0.4.3](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-wan/0.4.3/avm/res/network/virtual-wan). Virtual WAN uses branch-to-branch connectivity when the original omits this setting.

## Resolve private endpoints from branches and spokes

The [Private Link DNS companion](private-link-dns/README.md) connects a workload and an operations spoke to a secured hub. Use one or two regional resolver extensions for on-premises forwarding to Azure Blob private endpoints.
