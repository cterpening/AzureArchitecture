# Architecture Decision Record — Private Endpoint Hub

## Status
Implemented

## Context

Enterprise Azure landing zones need a consistent, central pattern for connecting Azure PaaS services to workloads without traversing the public internet. Azure Private Link exposes PaaS services on private IP addresses within a VNet, but DNS must also resolve the service's FQDN to the private IP — not the public one. This architecture establishes a dedicated hub for centralising private DNS zones and private endpoints.

## Architecture Diagram

```
On-Premises (ExpressRoute/VPN)
         │
         │  DNS forward 168.63.129.16 queries → Inbound IP (10.0.2.x)
         ▼
┌────────────────────────────────────────────────────────────────────┐
│           Hub VNet (10.0.0.0/16)                                   │
│                                                                    │
│  ┌────────────────────────────────────┐                           │
│  │  DNS Private Resolver              │                           │
│  │  Inbound:  10.0.2.0/28            │                           │
│  │  Outbound: 10.0.3.0/28            │                           │
│  └────────────┬───────────────────────┘                           │
│               │  Resolves via Azure DNS (168.63.129.16)           │
│               ▼                                                    │
│  ┌────────────────────────────────────┐                           │
│  │  Private DNS Zones (12 total)      │                           │
│  │  Each zone has A records for PEs   │                           │
│  └────────────────────────────────────┘                           │
│                                                                    │
│  ┌────────────────────────────────────┐                           │
│  │  snet-privateendpoints              │                           │
│  │  10.0.1.0/24                        │                           │
│  │  • pe-blob  → 10.0.1.4             │                           │
│  │  • pe-vault → 10.0.1.5             │                           │
│  │  • pe-openai → 10.0.1.6  (example)│                           │
│  └────────────────────────────────────┘                           │
└────────────────────────────────────────────────────────────────────┘
         │ VNet Peering + DNS Zone Link
         ▼
┌─────────────────────────────────────┐
│ Spoke VNet (Workload A)             │
│ VM resolves blob.core.windows.net   │
│ → Gets 10.0.1.4 (private)          │
│ → Traffic never leaves Azure        │
└─────────────────────────────────────┘
```

## Design Decisions

### AD-001: Centralised Private DNS Zones in Hub

**Decision**: All private DNS zones are hosted in a single hub resource group and linked to spoke VNets.

**Rationale**: The [CAF enterprise-scale landing zone](https://learn.microsoft.com/en-us/azure/architecture/landing-zones/caf) explicitly recommends centralising private DNS zones in a platform subscription's connectivity hub. Spoke teams don't manage DNS zones — they simply register private endpoints and the hub's zones auto-populate A records.

**Consequences**: Platform team must manage the hub subscription. New Azure services may require new DNS zone entries.

### AD-002: DNS Private Resolver for On-Premises

**Decision**: Deploy Azure DNS Private Resolver with inbound and outbound endpoints.

**Rationale**: On-premises DNS servers cannot use Azure's recursive resolver (168.63.129.16) directly. The DNS Private Resolver's inbound endpoint bridges on-premises DNS forwarders to Azure private DNS zones, enabling on-premises clients to resolve privatelink FQDNs to private IPs.

**Consequences**: DNS resolver requires dedicated /28 subnets for inbound and outbound endpoints. Inbound endpoint IP must be configured as a conditional forwarder on on-premises DNS servers.

### AD-003: 12 Pre-Deployed Private DNS Zones

**Decision**: Pre-deploy DNS zones for the 12 most common Azure PaaS services.

**Rationale**: Waiting for workloads to create their own DNS zones leads to duplication, conflicts, and unresolvable FQDNs. Pre-deploying common zones ensures workloads can immediately create private endpoints that resolve correctly.

**Consequences**: Empty zones are harmless; unused zones cost negligible amounts. New services (e.g., `privatelink.monitor.azure.com`) can be added to the `private_dns_zones` set without destroying existing zones.

### AD-004: Dedicated PE Subnet with Policy Disabled

**Decision**: Single `/24` subnet for all private endpoints with `PrivateEndpointNetworkPolicies = Disabled`.

**Rationale**: Azure requires private endpoint network policies to be disabled on subnets hosting private endpoints. A dedicated subnet separates PE traffic from other workloads and simplifies NSG rules.

**Consequences**: A `/24` supports up to 251 private endpoints. Scale to `/23` or `/22` for very large environments.

### AD-005: Network Deny-All on Storage and Key Vault

**Decision**: Both hub Storage and Key Vault default to `Deny` with `AzureServices` bypass.

**Rationale**: Demonstrates best-practice private-only access. Traffic must flow through the private endpoint; no public internet access.

**Consequences**: Initial deployment requires the private endpoints to be healthy before data plane operations succeed. Management operations (Azure Portal, ARM) work via `AzureServices` bypass.

## DNS Resolution Flow

```
1. App in Spoke VNet queries: mystorageaccount.blob.core.windows.net
2. Azure DNS intercepts (168.63.129.16)
3. CNAME record → mystorageaccount.privatelink.blob.core.windows.net
4. DNS zone lookup in hub: privatelink.blob.core.windows.net
5. A record → 10.0.1.4 (private endpoint IP)
6. Traffic flows via VNet peering to hub PE subnet
7. PE forwards to Storage service backend (Microsoft backbone)
```

## Security Architecture

| Layer | Control |
|-------|---------|
| Network | VNet isolation, PE-only access to Storage/KV |
| DNS | Private DNS zones resolve to private IPs only |
| NSG | Subnet-level defence-in-depth |
| Identity | Managed identity, Key Vault Secrets User RBAC |
| Logging | NSG diagnostic logs, Storage transaction logs |
| Key Vault | Deny-all, purge protection, RBAC auth |

## Operational Considerations

### Adding New Private Endpoints

1. Create private endpoint in hub PE subnet
2. Specify `private_dns_zone_group` referencing existing hub zone
3. A record is auto-populated in the DNS zone
4. Spoke VNets immediately resolve the FQDN to private IP (zones already linked)

### Scaling

- Add more spoke VNets: add their IDs to `spoke_vnet_ids` → zones auto-linked
- Add more service types: add zone name to `private_dns_zones` set
- Expand PE subnet to `/23` for 500+ endpoints

### On-Premises Integration

Configure conditional DNS forwarding on on-premises DNS servers:

```
Zone: privatelink.blob.core.windows.net → Forward to: <inbound_ip_output>
Zone: privatelink.vaultcore.azure.net   → Forward to: <inbound_ip_output>
# ... repeat for each privatelink zone
```

## References

- [Private Link and DNS integration at scale](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/private-link-hub-spoke-network)
- [Private endpoint DNS configuration](https://learn.microsoft.com/en-us/azure/private-link/private-endpoint-dns)
- [CAF connectivity landing zone](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/connectivity-to-azure-paas-services)
- [DNS Private Resolver overview](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)

---
*Made with IBM Bob — Azure Architecture Accelerator*
