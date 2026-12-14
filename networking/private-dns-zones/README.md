# Azure Private DNS Zones

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Summary

Centralized Private DNS Zones deployment for Azure Private Link resolution. Creates a hub-spoke VNet topology with zones for Blob, SQL Database, Key Vault, AI Search, and Container Registry, linked to both hub and spoke VNets for seamless private endpoint DNS resolution across the network.

## Source

[Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network)

## Implementations and local checks

| Implementation | Working directory | Verification |
|---|---|---|
| Original Terraform | [terraform/](terraform/) | Workspace on/off mock plans |
| AVM Terraform | [AVM_Terraform](AVM_Terraform/) | Two mock plans verify the five default zones, both VNet link targets, disabled auto-registration, and a custom zone with monitoring off |
| Original Bicep | [bicep](bicep/) | Reference snapshots for default, custom and empty zone lists |
| AVM Bicep | [AVM_Bicep](AVM_Bicep/) | Same resource IDs, tags, routing and DNS link properties, and deployment outputs in all three snapshots |

The AVM variants use published Private DNS Zone modules for the zones and their VNet links. Both disable module usage telemetry. Terraform creates the resource group, monitoring identity and optional workspace. Bicep uses an existing resource group and creates the networking and DNS resources. Use a dedicated group and a separate state for an AVM Terraform trial because zones and links have new Terraform addresses. [Terraform module 0.6.0](https://registry.terraform.io/modules/Azure/avm-res-network-privatednszone/azurerm/0.6.0) · [Bicep module 0.8.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/private-dns-zone/0.8.1/avm/res/network/private-dns-zone)

From `AVM_Terraform/`, run `terraform init -backend=false`, `terraform validate`, and `python tests/check_plans.py` with Terraform 1.13.5. For a live plan, initialize the dedicated backend, set `ARM_SUBSCRIPTION_ID`, and supply the same variables as the original. Choose a distinct workload or environment when testing alongside an existing deployment.

From `AVM_Bicep/`, run `python tests/validate.py --bicep <path-to-bicep>` with Bicep 0.49.2. The first run downloads the pinned module. Use `az deployment group what-if` with the AVM entry point and your target resource group for a live preview. DNS resolution from clients requires live verification.

## Category

`networking`

## Status

`implemented`

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│  Resource Group: rg-dns-dev                                          │
│                                                                      │
│  Hub VNet (10.0.0.0/16) ◄──── VNet Peering ────► Spoke VNet         │
│                                                   (10.1.0.0/16)     │
│                                                                      │
│  Private DNS Zones (linked to both VNets):                           │
│   ├─ privatelink.blob.core.windows.net                               │
│   ├─ privatelink.database.windows.net                                │
│   ├─ privatelink.vaultcore.azure.net                                 │
│   ├─ privatelink.search.windows.net                                  │
│   └─ privatelink.azurecr.io                                          │
└─────────────────────────────────────────────────────────────────────┘
```

## Deployed Resources

| Resource | Name Pattern | Notes |
|---|---|---|
| Resource Group | `rg-{workload}-{env}` | All resources container |
| Hub VNet | `vnet-hub-{workload}-{env}` | 10.0.0.0/16 |
| Spoke VNet | `vnet-spoke-{workload}-{env}` | 10.1.0.0/16 |
| VNet Peering | `peer-hub-to-spoke` / `peer-spoke-to-hub` | Bidirectional |
| Private DNS Zones | Per `private_dns_zones` variable | 5 default zones |
| VNet Links | Per zone × per VNet | 10 links (5 zones × 2 VNets) |

## Prerequisites

- Terraform >= 1.3.0 / Azure CLI with Bicep
- Set `ARM_SUBSCRIPTION_ID` for the native Terraform starter and register `Microsoft.Network`, `Microsoft.ManagedIdentity` and, when monitoring is enabled, `Microsoft.OperationalInsights`.

## Usage

### Terraform

The native configuration pins AzureRM 5.16.0. When upgrading from 3.x, back up the state, follow the 4.x and 5.x upgrade guides, and review a saved plan. Each existing hub and spoke link should keep its zone, VNet and registration setting. [Provider upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

```bash
cd networking/private-dns-zones/terraform
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az deployment group create \
  --resource-group rg-dns-dev \
  --template-file bicep/main.bicep \
  --parameters environment=dev workload=dns
```

## Customization

- Add more zones to `private_dns_zones` for other services (e.g., `privatelink.servicebus.windows.net`)
- Link additional spoke VNets by adding more `azurerm_private_dns_zone_virtual_network_link` resources
- Enable `registration_enabled = true` on a zone for automatic A-record registration from VMs
- In production, deploy zones in a dedicated DNS subscription for centralized management

## Operational Considerations

- Private DNS zones must be linked to each VNet that has private endpoints
- DNS resolution flows: VM → Azure DNS (168.63.129.16) → Private DNS Zone → Private IP
- Never use overlapping zone names (e.g., `blob.core.windows.net` vs `privatelink.blob.core.windows.net`)
- Azure Policy can audit/enforce that private endpoints have DNS records registered

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.08 | $2.50 | $30.00 |
| Including example usage | $0.54 | $16.54 | $198.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


- Private DNS zones: ~\$0.50/zone/month
- DNS queries: ~\$0.40/million queries
- VNet links: free (no charge per link)

## Security Considerations

- Private DNS zones resolve private endpoint IPs — no public IP exposure
- Ensure DNS security policies prevent split-horizon DNS attacks
- Restrict zone write access via RBAC (`Private DNS Zone Contributor` role)
- Use Azure Monitor DNS metrics to detect resolution failures

## Known Gaps / Post-Deploy Steps

- Additional spoke VNets must be linked manually after deployment
- Private endpoints for individual services not included — deploy per-service
- Azure Policy assignment for DNS enforcement not included

## Next Steps

- Add `privatelink.openai.azure.com` and `privatelink.cognitiveservices.azure.com` for AI services
- Link production spoke VNets to the centralized DNS zones
- Apply Azure Policy `Deny-PublicEndpoint-*` initiatives
