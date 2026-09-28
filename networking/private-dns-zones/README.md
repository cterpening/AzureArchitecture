# Azure Private DNS Zones

## Summary

Centralized Private DNS Zones deployment for Azure Private Link resolution. Creates a hub-spoke VNet topology with zones for Blob, SQL Database, Key Vault, AI Search, and Container Registry, linked to both hub and spoke VNets for seamless private endpoint DNS resolution across the network.

## Source

[Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network)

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
- `Microsoft.Network` resource provider registered

## Usage

### Terraform

```bash
cd networking/private-dns-zones
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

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
