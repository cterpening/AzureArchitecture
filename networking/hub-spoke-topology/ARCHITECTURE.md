# Hub-Spoke Network Topology - Detailed Design

## Overview
This document provides detailed design notes for the Azure hub-spoke network topology implementation. It explains the network segmentation model, peering behavior, routing decisions, security controls, and extension points for enterprise landing zones and shared services.

## Architecture Diagram

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                           Azure Subscription                                │
│                                                                              │
│  ┌──────────────────────── Resource Group ────────────────────────────────┐  │
│  │                                                                        │  │
│  │  ┌───────────────────── Hub VNet (10.0.0.0/16) ─────────────────────┐ │  │
│  │  │                                                                  │ │  │
│  │  │  GatewaySubnet        AzureFirewallSubnet      AzureBastionSubnet │ │  │
│  │  │  10.0.0.0/24          10.0.1.0/24              10.0.2.0/24        │ │  │
│  │  │                                                                  │ │  │
│  │  │  Shared Services Subnet (10.0.10.0/24)                          │ │  │
│  │  │   ┌──────────────┐   ┌──────────────┐   ┌────────────────────┐   │ │  │
│  │  │   │ DNS Forwarder│   │ Jump Host /  │   │ Shared Monitoring  │   │ │  │
│  │  │   │ / Resolver   │   │ Mgmt Utility │   │ or Platform Agent  │   │ │  │
│  │  │   └──────────────┘   └──────────────┘   └────────────────────┘   │ │  │
│  │  │                                                                  │ │  │
│  │  │  Azure Firewall (optional)                                       │ │  │
│  │  │   ┌──────────────────────────────────────────────────────────┐    │ │  │
│  │  │   │ Egress inspection, DNAT/SNAT, FQDN rules, logging       │    │ │  │
│  │  │   └──────────────────────────────────────────────────────────┘    │ │  │
│  │  └──────────────────────────────────────────────────────────────────┘ │  │
│  │                 ▲                            ▲                         │  │
│  │                 │ VNet Peering              │ VNet Peering            │  │
│  │                 │                            │                         │  │
│  │  ┌──────────────────── Spoke 1 ───────────────────┐                  │  │
│  │  │ VNet (10.1.0.0/16)                             │                  │  │
│  │  │ App Subnet (10.1.1.0/24)                       │                  │  │
│  │  │   Web/API/App workloads                        │                  │  │
│  │  └────────────────────────────────────────────────┘                  │  │
│  │                                                                        │  │
│  │  ┌──────────────────── Spoke 2 ───────────────────┐                  │  │
│  │  │ VNet (10.2.0.0/16)                             │                  │  │
│  │  │ App Subnet (10.2.1.0/24)                       │                  │  │
│  │  │   Data/App/Integration workloads               │                  │  │
│  │  └────────────────────────────────────────────────┘                  │  │
│  │                                                                        │  │
│  │  Optional future additions: VPN Gateway, ExpressRoute, Private DNS,   │  │
│  │  NVA, Azure Bastion, Private Endpoints, central egress policies       │  │
│  └────────────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### 1. Centralized Shared Services in the Hub
**Decision**: Place shared connectivity and security services in a dedicated hub VNet.

**Rationale**:
- Prevents duplication of shared infrastructure across workloads
- Simplifies control over routing, DNS, and egress
- Provides a common insertion point for security inspection
- Aligns with Azure enterprise-scale and landing zone guidance

**Trade-offs**:
- Creates a central dependency for shared network services
- Requires disciplined IP planning and routing governance
- Can increase complexity compared to a single-VNet design

### 2. Isolated Workloads in Spokes
**Decision**: Each workload boundary is deployed into its own spoke VNet.

**Rationale**:
- Strong isolation between application environments
- Easier delegation to application teams
- Independent scaling and lifecycle management
- Cleaner support for different compliance boundaries

**Trade-offs**:
- More VNet objects and peerings to manage
- Potentially higher operational overhead
- Requires non-overlapping CIDR planning

### 3. VNet Peering Instead of Gateway-Based East-West Connectivity
**Decision**: Use direct VNet peering between hub and spokes.

**Rationale**:
- Low latency over Azure backbone
- Lower complexity than transit through gateways for intra-Azure traffic
- Native support for hub-to-spoke connectivity
- Scales well for common landing zone patterns

**Trade-offs**:
- Peering is non-transitive
- Full mesh between spokes is intentionally avoided
- Traffic inspection requires route design, not just peering

### 4. Optional Centralized Egress Through Azure Firewall
**Decision**: Make Azure Firewall optional but first-class in the topology.

**Rationale**:
- Many enterprises require outbound inspection and logging
- Supports network and application rules
- Integrates with Azure-native monitoring and threat intelligence
- Can serve as the central enforcement point for spoke traffic

**Trade-offs**:
- Adds cost and deployment complexity
- Requires route tables and default route management
- Needs additional policy/rule authoring beyond base infrastructure

### 5. Reserved Platform Subnets in the Hub
**Decision**: Include reserved subnets for gateway, firewall, and bastion scenarios.

**Rationale**:
- Avoids disruptive subnet redesign later
- Preserves Azure-required subnet names and boundaries
- Makes the topology ready for future enterprise connectivity expansion

**Trade-offs**:
- Reserves address space that may not be used immediately
- Requires larger hub CIDR allocation up front

## Component Interactions

### Hub Shared Services Subnet
The shared services subnet is intended for:
- DNS forwarders or custom resolvers
- Jump hosts or management utilities
- Monitoring relays or platform agents
- Shared proxies or integration hosts

### Spoke Application Subnets
Each spoke contains an application subnet where workloads can be deployed:
- IaaS workloads such as web and application VMs
- Container platforms or orchestrator node pools
- Private endpoints to PaaS services
- Integration runtimes and internal APIs

### Firewall and Route Tables
When firewall is enabled:
- Azure Firewall is deployed to `AzureFirewallSubnet`
- A public IP is assigned for outbound translation and optional inbound publishing
- Route tables are associated to spoke application subnets
- Default route `0.0.0.0/0` points to the firewall private IP

### Peering Flags
The implementation exposes common peering controls:
- `allowVirtualNetworkAccess`
- `allowForwardedTraffic`
- `allowGatewayTransit`
- `useRemoteGateways`

These support expansion to hybrid connectivity while keeping defaults manageable.

## Routing Model

### Without Firewall
- Spokes communicate with hub resources using system routes over VNet peering
- Internet-bound traffic exits directly from spoke resources unless workload-specific controls are added
- Spoke-to-spoke traffic is not automatically transitive through the hub

### With Firewall
- Spoke application subnet route tables direct `0.0.0.0/0` to the Azure Firewall private IP
- Hub-shared services remain directly reachable through peering
- Additional user-defined routes can be introduced for specific prefix inspection patterns

## Security Model

### Network Security Groups
The implementation uses NSGs as baseline controls:
- Hub shared services subnet NSG
- Per-spoke application subnet NSG

Example control objectives:
- Restrict management access
- Allow required east-west traffic only
- Deny unnecessary inbound access
- Support app-specific augmentation after deployment

### Central Inspection
Azure Firewall provides:
- Centralized egress inspection
- Logging and diagnostics integration points
- Rule-based network control
- Future support for FQDN filtering and DNAT use cases

### Administrative Access
The design reserves for:
- Azure Bastion in `AzureBastionSubnet`
- Gateway-based admin connectivity
- Private access patterns for workloads that should not have public endpoints

## Scalability and Growth

### Adding New Spokes
The topology is designed to grow by adding more spoke definitions:
- New non-overlapping address spaces
- New peerings to the hub
- Optional route table association for centralized egress
- Team or environment-specific segmentation

### Supporting Multiple Environments
Separate environments can be modeled by:
- Separate spoke VNets per environment
- Separate hub-spoke deployments per region or business unit
- Separate subscriptions with central connectivity controls

### Regional Expansion
This implementation is single-region by default, but can be extended for:
- Multi-region hubs
- Inter-region VNet peering
- Global load balancing
- Disaster recovery landing zones

## Operational Guidance

### IP Address Planning
Before deployment:
- Reserve enough address space in the hub for future platform services
- Ensure no overlap with on-premises, branch, or other Azure environments
- Keep spoke CIDRs predictable for route summarization and governance

### Monitoring and Diagnostics
Recommended follow-up configuration:
- Enable NSG flow logs or equivalent traffic analytics
- Enable Azure Firewall diagnostics and logs
- Monitor peering status after network changes
- Validate effective routes on representative workload NICs

### Change Management
Use infrastructure-as-code for:
- Route changes
- Peering changes
- NSG baselines
- Firewall enablement and policy rollout

## Known Limitations of This Implementation
- No VPN or ExpressRoute gateways are deployed
- Azure Firewall rules are not authored in the base template
- No Private DNS or DNS forwarder VMs are included
- No workload resources are placed in spokes by default
- No DDoS Network Protection plan is included

## Recommended Extensions
- Azure Firewall Policy with environment-specific rule collections
- Private DNS Zones and hub-hosted DNS forwarding
- ExpressRoute or VPN gateway integration
- Private endpoints for PaaS services in spokes
- Azure Monitor diagnostic settings for all network resources
- Azure Policy guardrails for approved CIDRs and peering behavior