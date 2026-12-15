# Private Endpoint Hub — Landing Zone Connectivity

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

The [cross-tenant private app](cross-tenant-app/) connects an independently managed consumer tenant to a provider's App Service through a manually approved private endpoint.

> **Source**: [Azure Architecture Center — Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network)
> **Category**: Networking
> **CAF Aligned**: ✅ | **Terraform**: ✅ | **Bicep**: ✅

## Overview

This pattern deploys a **centralised Private Endpoint Hub** for enterprise landing zones. A dedicated hub VNet hosts all private DNS zones and a DNS Private Resolver, enabling spoke workloads to resolve Azure PaaS service FQDNs to private IP addresses — both from Azure and from on-premises via ExpressRoute/VPN.

## Implementation differences and verification

Both starters define a hub VNet, private DNS zones with hub links, and private endpoints for **Storage Blob and Key Vault**. The Azure SQL DNS zone is for a separate workload; this starter does not create a SQL server or SQL private endpoint.

| Area | Terraform | Bicep |
|---|---|---|
| Resource group | Creates and manages the group | Uses an existing group |
| Private endpoint DNS registration | Configures Blob and Key Vault zone groups | Set `enableEndpointDnsZoneGroups: true` to manage both zone groups; off by default for compatibility |
| DNS Private Resolver | Creates inbound and outbound endpoints when enabled | Creates the resolver and inbound endpoint when enabled. Set `enableDnsOutboundEndpoint: true` to also create the outbound endpoint; off by default |
| Cloud DNS suffixes | Uses commercial Azure zone names | Uses commercial Azure zone names; the compiler warns on hardcoded Azure suffixes |

VNet links alone do not register private endpoint records. Before enabling managed zone groups on an existing deployment, check whether the endpoints already have manually managed groups. Review the change with ARM what-if and reconcile existing ownership rather than creating competing groups. In a fresh lab, enable the zone groups and verify that Blob and Key Vault names resolve to the private endpoints from the hub and intended spokes.

An outbound endpoint alone does not configure external DNS forwarding. Neither starter supplies a forwarding ruleset, ruleset links, forwarding rules, or target DNS servers; configure those separately if required. The additional outbound endpoint can incur charges. Do not use the commercial DNS zone names unchanged in Azure Government or Azure China.

Run `python3 bicep/tests/validate.py` from this starter with Bicep CLI on the path. The test checks opt-in defaults, distinct Blob/Vault group targets, dependencies and resolver gating. The existing commercial-suffix lint warnings are expected. Terraform validation and both mock plans also pass with Terraform 1.13.5 and AzureRM 5.16.0. Run `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate`, and `terraform -chdir=terraform test` from this starter. Tests cover the default resolver, distinct Blob and Key Vault zone groups, and turning off resolver and monitoring resources. No Azure deployment, runtime DNS lookup, or forwarding test was performed.

## Architecture

```
┌──────────────────────────────────────────────────────────────────────────┐
│ Hub Resource Group: rg-<project>-<env>-<suffix>                          │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐  │
│  │  Hub VNet  10.0.0.0/16                                             │  │
│  │                                                                    │  │
│  │  ┌────────────────────────┐  ┌──────────────┐  ┌───────────────┐  │  │
│  │  │  snet-privateendpoints │  │ snet-dns-in  │  │ snet-dns-out  │  │  │
│  │  │  10.0.1.0/24           │  │ 10.0.2.0/28  │  │ 10.0.3.0/28  │  │  │
│  │  └───────────┬────────────┘  └──────┬───────┘  └───────┬───────┘  │  │
│  │              │                      │                  │           │  │
│  │  ┌───────────▼──────────────────────▼──────────────────▼────────┐ │  │
│  │  │              Private DNS Zones (12 zones)                    │ │  │
│  │  │  • privatelink.blob.core.windows.net                         │ │  │
│  │  │  • privatelink.vaultcore.azure.net                           │ │  │
│  │  │  • privatelink.openai.azure.com                              │ │  │
│  │  │  • privatelink.search.windows.net  ... (9 more)             │ │  │
│  │  └──────────────────────────────────────────────────────────────┘ │  │
│  │                                                                    │  │
│  │  ┌─────────────────────────────────────────────────────────────┐  │  │
│  │  │  DNS Private Resolver (optional)                            │  │  │
│  │  │  Inbound IP: resolves Azure DNS from on-premises            │  │  │
│  │  └─────────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────────┘  │
│                                                                          │
│  Sample private endpoints in hub subnet:                                 │
│  • pe-st<name>-blob  →  Storage Account (private)                       │
│  • pe-kv-<name>      →  Key Vault (private)                             │
└──────────────────────────────────────────────────────────────────────────┘
         │ VNet Peering                │ VNet Peering
         ▼                             ▼
  ┌─────────────┐               ┌─────────────┐
  │  Spoke VNet │               │  Spoke VNet │
  │  (workload) │               │  (workload) │
  └─────────────┘               └─────────────┘
```

## Private DNS Zones Deployed

| DNS Zone | Service |
|----------|---------|
| `privatelink.blob.core.windows.net` | Azure Blob Storage |
| `privatelink.file.core.windows.net` | Azure File Storage |
| `privatelink.queue.core.windows.net` | Azure Queue Storage |
| `privatelink.table.core.windows.net` | Azure Table Storage |
| `privatelink.vaultcore.azure.net` | Azure Key Vault |
| `privatelink.servicebus.windows.net` | Azure Service Bus |
| `privatelink.database.windows.net` | Azure SQL Database |
| `privatelink.documents.azure.com` | Azure Cosmos DB |
| `privatelink.search.windows.net` | Azure AI Search |
| `privatelink.openai.azure.com` | Azure OpenAI |
| `privatelink.azurewebsites.net` | Azure App Service |
| `privatelink.azurecr.io` | Azure Container Registry |

## Resources Deployed

| Resource | Type | Purpose |
|----------|------|---------|
| Hub VNet | `azurerm_virtual_network` | Central connectivity hub |
| PE Subnet | `azurerm_subnet` | Hosts all private endpoints |
| DNS Inbound Subnet | `azurerm_subnet` | DNS resolver inbound (delegated) |
| DNS Outbound Subnet | `azurerm_subnet` | DNS resolver outbound (delegated) |
| Private DNS Zones (12) | `azurerm_private_dns_zone` | Per-service private DNS |
| DNS Zone Hub Links | `azurerm_private_dns_zone_virtual_network_link` | Auto-resolve in hub |
| DNS Private Resolver | `azurerm_private_dns_resolver` (optional) | On-prem DNS forwarding |
| Storage Account | `azurerm_storage_account` | Hub artifacts (private) |
| Storage Private Endpoint | `azurerm_private_endpoint` | Blob PE example |
| Key Vault | `azurerm_key_vault` | Secrets (private) |
| Key Vault Private Endpoint | `azurerm_private_endpoint` | Vault PE example |
| NSG | `azurerm_network_security_group` | Defence-in-depth |
| Log Analytics | `azurerm_log_analytics_workspace` | Centralized logs |
| User Identity | `azurerm_user_assigned_identity` | Secretless auth |

## CAF Compliance

- **Naming**: `vnet-hub-`, `snet-`, `dnspr-`, `kv-`, `log-`, `id-`
- **Tagging**: 6 mandatory tags — `Environment`, `Workload`, `ManagedBy`, `Owner`, `CostCenter`, `DataClassification`
- **Network**: PE subnet with `PrivateEndpointNetworkPolicies = Disabled`
- **Storage/KV**: Network deny-all, AzureServices bypass only
- **DNS**: Centralised zones, spoke VNets linked automatically
- **Monitoring**: NSG diagnostic settings → Log Analytics

## Prerequisites

- Azure subscription with VNet/PE quota in target region
- `terraform` ≥ 1.0 or `az` CLI ≥ 2.50

## Deployment — Terraform

```bash
cd networking/private-endpoint-hub

cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit as needed

terraform -chdir=terraform init
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
```

## Deployment — Bicep

```bash
az group create --name rg-pehub-dev --location eastus

az deployment group create \
  --resource-group rg-pehub-dev \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.example.json
```

## Adding a Spoke

After deploying the hub, add spoke VNets to receive DNS resolution:

```hcl
# In spoke module or root config:
module "spoke_dns_links" {
  # Link spoke to hub's DNS zones via hub_vnet_ids output
}

# OR add spoke ID to terraform.tfvars:
spoke_vnet_ids = [
  "/subscriptions/.../virtualNetworks/vnet-spoke-workloada"
]
```

## Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `hub_vnet_address_space` | `10.0.0.0/16` | Hub VNet CIDR |
| `pe_subnet_prefix` | `10.0.1.0/24` | Private endpoints subnet |
| `enable_dns_resolver` | `true` | Deploy DNS Private Resolver |
| `spoke_vnet_ids` | `[]` | Spoke VNets to peer and link DNS |

## References

- [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network)
- [Azure Private Endpoint DNS configuration](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns)
- [Azure DNS Private Resolver](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)
- [Hub-spoke network topology](https://learn.microsoft.com/en-us/azure/architecture/networking/hub-spoke-vwan-architecture)

---
*Made with IBM Bob — Azure Architecture Accelerator*

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 2 mock plans run locally. The workload uses [avm-res-network-dnsresolver 0.9.0](https://registry.terraform.io/modules/Azure/avm-res-network-dnsresolver/azurerm/0.9.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/private-endpoint-hub/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/dns-resolver 0.5.8](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/dns-resolver/0.5.8/avm/res/network/dns-resolver).

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $12.51 | $380.60 | $4,567.20 |
| Including example usage | $12.92 | $392.91 | $4,714.90 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
