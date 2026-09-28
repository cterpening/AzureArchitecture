# Architecture: Azure Private DNS Zones

## Design Decisions

### Centralized DNS Hub Model
All Private DNS zones live in a central resource group (typically in the hub subscription). Each spoke VNet is linked to these zones, ensuring consistent name resolution across the network without per-spoke zone duplication.

### Why `registration_enabled = false`
Auto-registration registers VM NIC IPs — not private endpoint IPs. For Private Link scenarios, private endpoint DNS records are auto-created by Azure when a private endpoint is created. Enabling registration would create conflicting records.

### VNet Peering vs DNS Forwarder
This pattern links zones directly to both hub and spoke VNets. In large enterprise environments, use Azure DNS Private Resolver (separate pattern) with forwarding rules instead of direct zone links to reduce management overhead.

## DNS Resolution Flow

```
VM in Spoke VNet
   │
   │ query: myaccount.blob.core.windows.net
   ▼
Azure DNS Resolver (168.63.129.16)
   │
   │ CNAME → myaccount.privatelink.blob.core.windows.net
   ▼
Private DNS Zone: privatelink.blob.core.windows.net
   │ (linked to spoke VNet)
   │ A record → 10.x.x.x (private endpoint IP)
   ▼
Private Endpoint (in spoke or hub subnet)
   │
   ▼
Azure Blob Storage (private)
```

## Zone Coverage

| Service | DNS Zone |
|---|---|
| Azure Blob Storage | `privatelink.blob.core.windows.net` |
| Azure SQL Database | `privatelink.database.windows.net` |
| Azure Key Vault | `privatelink.vaultcore.azure.net` |
| Azure AI Search | `privatelink.search.windows.net` |
| Azure Container Registry | `privatelink.azurecr.io` |
| Azure OpenAI | `privatelink.openai.azure.com` (add manually) |
| Azure Service Bus | `privatelink.servicebus.windows.net` (add manually) |

## Topology Diagram

```
┌───────────────────────────────────────────────────────────────┐
│ Hub VNet (10.0.0.0/16)                                         │
│  ├─ DNS Zone Link: privatelink.blob... (registration=false)   │
│  ├─ DNS Zone Link: privatelink.database... (registration=false)│
│  └─ ... (5 zones total)                                        │
│                                                                │
│    ◄─── VNet Peering ───►                                      │
│                                                                │
│ Spoke VNet (10.1.0.0/16)                                       │
│  ├─ DNS Zone Link: privatelink.blob... (registration=false)   │
│  └─ ... (5 zones total)                                        │
│                                                                │
│ Resource Group: rg-dns-dev                                     │
│  ├─ privatelink.blob.core.windows.net (A records added by PE)  │
│  ├─ privatelink.database.windows.net                           │
│  ├─ privatelink.vaultcore.azure.net                            │
│  ├─ privatelink.search.windows.net                             │
│  └─ privatelink.azurecr.io                                     │
└───────────────────────────────────────────────────────────────┘
```

## Security Architecture

| Control | Implementation |
|---|---|
| Network isolation | Private endpoints resolve to private IPs only |
| DNS security | Centralized zones prevent rogue DNS records |
| RBAC | `Private DNS Zone Contributor` for zone management |
| CAF tagging | All 6 mandatory tags applied |

## Scalability

- Add more zones with no architectural changes — just extend `private_dns_zones` variable
- Add spoke VNets by adding more `azurerm_private_dns_zone_virtual_network_link` resources
- For 100+ VNets, migrate to Azure DNS Private Resolver pattern for forwarding
