# Azure Virtual WAN — Detailed Design

## Overview
This document describes the design decisions, component interactions, and operational guidance for the Virtual WAN hub-spoke pattern. The Virtual WAN model replaces the manually-managed hub VNet and peering topology with a Microsoft-managed transit fabric.

## Architecture Diagram

```text
┌──────────────────────────────────────────────────────────────────────────────┐
│                           Azure Subscription                                 │
│                                                                              │
│  ┌──────────────────────── Resource Group ──────────────────────────────┐   │
│  │                                                                       │   │
│  │            ┌─────────── Virtual WAN (Standard) ──────────┐           │   │
│  │            │                                              │           │   │
│  │            │   ┌────────── Virtual Hub ──────────┐        │           │   │
│  │            │   │   address_prefix: 10.0.0.0/23   │        │           │   │
│  │            │   │                                 │        │           │   │
│  │            │   │   ┌────────────┐  ┌──────────┐  │        │           │   │
│  │            │   │   │ VPN Gateway│  │  ER GW   │  │        │           │   │
│  │            │   │   │ (always on)│  │(optional)│  │        │           │   │
│  │            │   │   └────────────┘  └──────────┘  │        │           │   │
│  │            │   │                                 │        │           │   │
│  │            │   │   Hub Connection   Hub Connection│        │           │   │
│  │            │   └───────────┬─────────────┬───────┘        │           │   │
│  │            └───────────────┼─────────────┼────────────────┘           │   │
│  │                            │             │                             │   │
│  │    ┌───────────────────────┘             └──────────────────────┐     │   │
│  │    │                                                             │     │   │
│  │    ▼                                                             ▼     │   │
│  │  ┌──────────── Spoke 1 VNet ────────────┐  ┌──────── Spoke 2 VNet ──┐ │   │
│  │  │  10.10.0.0/16                        │  │  10.20.0.0/16          │ │   │
│  │  │  (workload subnets added separately) │  │  (workload subnets)    │ │   │
│  │  └──────────────────────────────────────┘  └────────────────────────┘ │   │
│  │                                                                       │   │
│  │  ┌─── Log Analytics ──────────────────────────────────────────────┐  │   │
│  │  │  Diagnostic Setting → Virtual Hub (allLogs + AllMetrics)       │  │   │
│  │  └────────────────────────────────────────────────────────────────┘  │   │
│  └───────────────────────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### 1. Virtual WAN Standard Tier
**Decision**: Deploy `type = "Standard"` Virtual WAN.

**Rationale**:
- Standard tier is required for ExpressRoute, VPN, and any-to-any transit
- Basic tier supports only site-to-site VPN and does not allow ExpressRoute coexistence
- Most enterprise connectivity scenarios require Standard

**Trade-offs**:
- Higher cost than Basic tier
- Basic sufficient for simple VPN-only branch connectivity

### 2. VPN Gateway Always Deployed
**Decision**: VPN Gateway is always deployed (not optional).

**Rationale**:
- VPN Gateway deployment is asynchronous and can take 45+ minutes
- Deploying it up front avoids blocking time when branch connectivity is needed
- Cost is relatively predictable once committed

**Trade-offs**:
- Incurs cost even when no VPN connections exist
- For pure ExpressRoute-only scenarios, this adds unnecessary spend

### 3. ExpressRoute Gateway Controlled by Flag
**Decision**: `enable_expressroute_gateway = false` by default.

**Rationale**:
- ExpressRoute circuits are provisioned outside Terraform and are prerequisite dependencies
- Deploying the gateway without a circuit wastes ~$110/month
- Flag allows enabling on demand without code changes

### 4. Spoke VNets Connected via Virtual Hub Connections
**Decision**: Use `azurerm_virtual_hub_connection` instead of classic VNet peering.

**Rationale**:
- vWAN manages all transit routing automatically — no manual route tables or UDRs needed for basic hub-spoke
- Connections propagate routes to the default route table automatically
- Enables future Routing Intent policies for Azure Firewall integration

**Trade-offs**:
- Spoke-to-spoke transit requires either routing intent or explicit static routes
- Less control over routing compared to manual UDRs in classic hub-spoke

### 5. Diagnostics Targeting the Virtual Hub
**Decision**: `azurerm_monitor_diagnostic_setting` targets `azurerm_virtual_hub.main.id`.

**Rationale**:
- Virtual Hub is the central transit point — its logs capture routing table changes, gateway events, and BGP activity
- Hub-level monitoring provides the widest network visibility from a single diagnostic resource

## Component Interactions

### Transit Routing
- All spoke-to-spoke and spoke-to-on-premises traffic routes through the Virtual Hub automatically
- No custom route tables or UDRs are required for basic spoke isolation and hub transit
- ExpressRoute and VPN routes are propagated to the hub default route table

### Hub Connections
Each `azurerm_virtual_hub_connection` creates a bidirectional association that:
- Propagates spoke routes to the hub default route table
- Allows spoke VMs to reach hub services and remote branches
- Supports optional static route overrides for more granular control

### Monitoring
- Log Analytics receives Virtual Hub diagnostic logs
- Hub logs include routing events, gateway connection status, and BGP sessions
- Spoke-level NSG flow logs should be added when workload subnets are defined

## Security Model
- Spoke isolation is enforced by the hub routing fabric — spokes do not communicate directly
- For east-west inspection, add `azurerm_virtual_hub_routing_intent` with Azure Firewall
- All management resources use the user-assigned managed identity for RBAC
- CAF tags on all resources enable policy-based governance and cost allocation

## Operational Guidance

### Adding VPN Branch Connectivity
```hcl
resource "azurerm_vpn_site" "branch" {
  name                = "vpnsite-branch1"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  virtual_wan_id      = azurerm_virtual_wan.main.id
  address_cidrs       = ["192.168.1.0/24"]
  link { name = "link1"; ip_address = "1.2.3.4" }
}
```

### Adding ExpressRoute Connection
Enable the gateway first (`enable_expressroute_gateway = true`), then add `azurerm_express_route_connection` referencing the circuit authorization.

### Spoke Subnets
Add `azurerm_subnet` blocks inside spoke VNets after finalizating workload IP design. Associate NSGs for subnet-level traffic control.

## Known Limitations
- VPN site connections and ER circuit connections are not deployed — these depend on external infrastructure
- No Azure Firewall deployed — spoke-to-spoke and egress traffic is uninspected
- Spoke VNets have no subnets by default — add workload subnets after deployment
- Single region — extend with additional hubs in other regions for global topology
