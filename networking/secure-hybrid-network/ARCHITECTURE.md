# Secure Hybrid Network - Architecture Documentation

## Overview

This architecture implements a secure hybrid network that connects an on-premises datacenter to Azure using a site-to-site VPN connection with multiple layers of security controls. The design follows defense-in-depth principles with network segmentation, centralized security enforcement, and comprehensive monitoring.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           On-Premises Network                            │
│                                                                           │
│  ┌──────────────┐                                                        │
│  │   Internal   │                                                        │
│  │   Network    │                                                        │
│  │ 192.168.0.0  │                                                        │
│  └──────┬───────┘                                                        │
│         │                                                                 │
│  ┌──────▼───────┐                                                        │
│  │  VPN Device  │                                                        │
│  │ (Firewall)   │                                                        │
│  └──────┬───────┘                                                        │
└─────────┼─────────────────────────────────────────────────────────────┘
          │
          │ IPsec VPN Tunnel (Encrypted)
          │
┌─────────▼─────────────────────────────────────────────────────────────┐
│                          Azure Virtual Network                          │
│                            (10.0.0.0/16)                                │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────┐   │
│  │                    GatewaySubnet (10.0.0.0/27)                  │   │
│  │                                                                  │   │
│  │  ┌──────────────────┐         ┌──────────────────┐            │   │
│  │  │   VPN Gateway    │◄────────┤ Local Network    │            │   │
│  │  │   (VpnGw1AZ)     │         │    Gateway       │            │   │
│  │  └────────┬─────────┘         └──────────────────┘            │   │
│  └───────────┼──────────────────────────────────────────────────┘   │
│              │                                                          │
│              │ User-Defined Routes                                     │
│              │                                                          │
│  ┌───────────▼──────────────────────────────────────────────────────┐ │
│  │              AzureFirewallSubnet (10.0.255.0/26)                  │ │
│  │                                                                    │ │
│  │  ┌──────────────────────────────────────────────────────────┐   │ │
│  │  │              Azure Firewall (Standard/Premium)            │   │ │
│  │  │  • Application Rules                                      │   │ │
│  │  │  • Network Rules                                          │   │ │
│  │  │  • Threat Intelligence                                    │   │ │
│  │  │  • IDPS (Premium)                                         │   │ │
│  │  └────────────────┬─────────────────────────────────────────┘   │ │
│  └───────────────────┼──────────────────────────────────────────────┘ │
│                      │                                                  │
│                      │ Inspected Traffic                                │
│                      │                                                  │
│  ┌───────────────────▼──────────────────────────────────────────────┐ │
│  │                  DMZ Subnet (10.0.1.0/24)                         │ │
│  │                                                                    │ │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐                 │ │
│  │  │    NVA     │  │    NVA     │  │  Jump Box  │                 │ │
│  │  │ (Optional) │  │ (Optional) │  │ (Optional) │                 │ │
│  │  └────────────┘  └────────────┘  └────────────┘                 │ │
│  │                                                                    │ │
│  │  NSG: Restrict inbound/outbound traffic                          │ │
│  └───────────────────┬──────────────────────────────────────────────┘ │
│                      │                                                  │
│  ┌───────────────────▼──────────────────────────────────────────────┐ │
│  │              Internal Subnet (10.0.2.0/24)                        │ │
│  │                                                                    │ │
│  │  ┌────────────┐  ┌────────────┐  ┌────────────┐                 │ │
│  │  │  App VM 1  │  │  App VM 2  │  │  Database  │                 │ │
│  │  │            │  │            │  │            │                 │ │
│  │  └────────────┘  └────────────┘  └────────────┘                 │ │
│  │                                                                    │ │
│  │  NSG: Allow only required traffic                                │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐ │
│  │            AzureBastionSubnet (10.0.3.0/27)                       │ │
│  │                                                                    │ │
│  │  ┌──────────────────────────────────────────────────────────┐   │ │
│  │  │                   Azure Bastion                           │   │ │
│  │  │  • Secure RDP/SSH access                                 │   │ │
│  │  │  • No public IPs on VMs                                  │   │ │
│  │  └──────────────────────────────────────────────────────────┘   │ │
│  └──────────────────────────────────────────────────────────────────┘ │
│                                                                          │
└──────────────────────────────────────────────────────────────────────┘

         ┌──────────────────────────────────────────────┐
         │         Monitoring & Logging                  │
         │                                               │
         │  ┌────────────────┐  ┌────────────────────┐ │
         │  │ Log Analytics  │  │  Network Watcher   │ │
         │  │   Workspace    │  │                    │ │
         │  └────────────────┘  └────────────────────┘ │
         │                                               │
         │  • VPN Gateway Logs                          │
         │  • Firewall Logs                             │
         │  • NSG Flow Logs                             │
         │  • Traffic Analytics                         │
         └──────────────────────────────────────────────┘
```

## Components

### 1. Virtual Network (VNet)

**Purpose**: Provides isolated network space in Azure with multiple subnets for different security zones.

**Configuration**:
- Address Space: `10.0.0.0/16`
- DNS Servers: Azure-provided or custom
- DDoS Protection: Standard or Premium

**Subnets**:
1. **GatewaySubnet** (`10.0.0.0/27`): Reserved for VPN Gateway
2. **AzureFirewallSubnet** (`10.0.255.0/26`): Reserved for Azure Firewall
3. **DMZ Subnet** (`10.0.1.0/24`): Perimeter network for internet-facing resources
4. **Internal Subnet** (`10.0.2.0/24`): Backend workloads and databases
5. **AzureBastionSubnet** (`10.0.3.0/27`): Reserved for Azure Bastion

### 2. VPN Gateway

**Purpose**: Provides encrypted site-to-site connectivity between on-premises and Azure.

**SKU Options**:
- **VpnGw1AZ** is the default and uses Generation1.
- **VpnGw2AZ** and **VpnGw3AZ** support Generation1 and Generation2. [Gateway SKU specifications](https://learn.microsoft.com/en-us/azure/vpn-gateway/about-gateway-skus)

**Features**:
- Active-active configuration (optional)
- BGP support for dynamic routing
- IKEv2 and IPsec protocols
- Multiple authentication methods
- Point-to-site VPN support

**Configuration**:
```hcl
Gateway Type: VPN
VPN Type: Route-based
SKU: VpnGw1AZ (or VpnGw2AZ or VpnGw3AZ)
Active-Active: Enabled (optional)
BGP: Enabled (optional)
```

### 3. Local Network Gateway

**Purpose**: Represents the on-premises VPN device in Azure.

**Configuration**:
- Gateway IP Address: Public IP of on-premises VPN device
- Address Space: On-premises network ranges (e.g., `192.168.0.0/16`)
- BGP Settings: ASN and BGP peer IP (if using BGP)

### 4. VPN Connection

**Purpose**: Establishes the encrypted tunnel between Azure and on-premises.

**Configuration**:
- Connection Type: IPsec
- Shared Key: Pre-shared key for authentication
- IKE Protocol: IKEv2
- IPsec/IKE Policy: Custom or default
- Connection Mode: Default or Responder Only

**IPsec Parameters**:
```
IKE Phase 1:
- Encryption: AES256
- Integrity: SHA256
- DH Group: DHGroup2
- SA Lifetime: 28800 seconds

IKE Phase 2:
- Encryption: AES256
- Integrity: SHA256
- PFS Group: PFS2
- SA Lifetime: 27000 seconds
```

### 5. Azure Firewall

**Purpose**: Centralized network security and traffic filtering.

**SKU Options**:
- **Standard**: Basic firewall capabilities, $1.25/hour + $0.016/GB
- **Premium**: Advanced threat protection, IDPS, TLS inspection, $0.875/hour + $0.008/GB
- **Basic**: Cost-optimized for SMB, $0.35/hour + $0.008/GB

**Features**:
- Application FQDN filtering
- Network traffic filtering
- Threat intelligence-based filtering
- IDPS (Premium)
- TLS inspection (Premium)
- Web categories filtering
- Forced tunneling support

**Rule Collections**:
1. **Application Rules**: FQDN-based filtering (HTTP/HTTPS)
2. **Network Rules**: IP/Port-based filtering
3. **NAT Rules**: Inbound DNAT for published services

### 6. Network Security Groups (NSGs)

**Purpose**: Subnet and NIC-level traffic filtering.

**DMZ Subnet NSG**:
```
Inbound Rules:
- Allow VPN Gateway traffic
- Allow Azure Firewall traffic
- Deny all other inbound

Outbound Rules:
- Allow to Internal Subnet
- Allow to Internet (via Firewall)
- Deny all other outbound
```

**Internal Subnet NSG**:
```
Inbound Rules:
- Allow from DMZ Subnet
- Allow from VPN Gateway
- Deny all other inbound

Outbound Rules:
- Allow to DMZ Subnet
- Allow to Internet (via Firewall)
- Deny all other outbound
```

### 7. User-Defined Routes (UDRs)

**Purpose**: Control traffic flow through security appliances.

**Route Tables**:

**DMZ Subnet Routes**:
```
Destination: 0.0.0.0/0
Next Hop: Azure Firewall
Purpose: Force internet traffic through firewall

Destination: 10.0.2.0/24
Next Hop: Azure Firewall
Purpose: Inspect traffic to internal subnet
```

**Internal Subnet Routes**:
```
Destination: 0.0.0.0/0
Next Hop: Azure Firewall
Purpose: Force internet traffic through firewall

Destination: 192.168.0.0/16
Next Hop: VPN Gateway
Purpose: Route on-premises traffic through VPN
```

### 8. Azure Bastion

**Purpose**: Secure RDP/SSH access without public IPs on VMs.

**SKU Options**:
- **Basic**: Standard features, $140/month
- **Standard**: Additional features (IP-based connection, custom ports), $140/month

**Features**:
- HTML5-based access via Azure Portal
- No public IP required on VMs
- Protection against port scanning
- Hardened against brute force attacks
- Integrated with Azure RBAC

### 9. Log Analytics Workspace

**Purpose**: Centralized logging and monitoring.

**Data Sources**:
- VPN Gateway diagnostics
- Azure Firewall logs
- NSG flow logs
- Azure Bastion logs
- VM diagnostics

**Log Categories**:
- Gateway diagnostic logs
- Tunnel diagnostic logs
- Route diagnostic logs
- IKE diagnostic logs
- P2S diagnostic logs

### 10. Network Watcher

**Purpose**: Network monitoring and diagnostics.

**Features**:
- Connection Monitor
- NSG flow logs
- Traffic Analytics
- Packet capture
- IP flow verify
- Next hop
- VPN troubleshoot

## Traffic Flows

### 1. Inbound from On-Premises to Azure

```
On-Premises → VPN Device → VPN Tunnel → VPN Gateway → 
Azure Firewall → DMZ Subnet → Internal Subnet
```

**Security Controls**:
1. VPN encryption (IPsec)
2. Azure Firewall inspection
3. NSG rules on DMZ subnet
4. NSG rules on Internal subnet

### 2. Outbound from Azure to On-Premises

```
Internal Subnet → Azure Firewall → VPN Gateway → 
VPN Tunnel → VPN Device → On-Premises
```

**Security Controls**:
1. NSG rules on Internal subnet
2. Azure Firewall inspection
3. VPN encryption (IPsec)
4. On-premises firewall rules

### 3. Outbound to Internet from Azure

```
Internal Subnet → Azure Firewall → Internet
```

**Security Controls**:
1. NSG rules on Internal subnet
2. Azure Firewall application/network rules
3. Threat intelligence filtering
4. IDPS (if Premium)

### 4. Management Access via Bastion

```
Administrator → Azure Portal → Azure Bastion → VM (RDP/SSH)
```

**Security Controls**:
1. Azure AD authentication
2. RBAC authorization
3. No public IP on VM
4. Session recording (optional)

## Security Architecture

### Defense in Depth Layers

**Layer 1: Perimeter Security**
- VPN Gateway with IPsec encryption
- Azure Firewall with threat intelligence
- DDoS Protection

**Layer 2: Network Security**
- Network segmentation with subnets
- NSGs on all subnets
- UDRs for traffic steering
- Azure Firewall for inspection

**Layer 3: Application Security**
- Application-level filtering
- FQDN-based rules
- TLS inspection (Premium)
- Web categories filtering

**Layer 4: Identity and Access**
- Azure AD integration
- RBAC for resource access
- Managed identities
- Just-in-time VM access

**Layer 5: Data Security**
- Encryption at rest
- Encryption in transit
- Azure Disk Encryption
- Key Vault for secrets

### Zero Trust Principles

1. **Verify Explicitly**: All connections authenticated and authorized
2. **Least Privilege Access**: Minimal permissions granted
3. **Assume Breach**: Continuous monitoring and threat detection

## High Availability

### VPN Gateway HA

**Active-Active Configuration**:
- Two gateway instances
- Two public IPs
- Two tunnels to on-premises
- Automatic failover

**Zone-Redundant Gateway**:
- Deployed across availability zones
- Higher SLA (99.99%)
- Resilient to zone failures

### Azure Firewall HA

**Availability Zones**:
- Deploy across multiple zones
- Automatic failover
- 99.99% SLA

**Forced Tunneling**:
- Route internet traffic through on-premises
- Maintain existing security controls
- Hybrid security posture

## Monitoring and Diagnostics

### Key Metrics

**VPN Gateway**:
- Tunnel bandwidth
- Tunnel ingress/egress bytes
- Tunnel packet drop count
- BGP peer status

**Azure Firewall**:
- Application rule hit count
- Network rule hit count
- Throughput
- SNAT port utilization
- Firewall health state

**NSG Flow Logs**:
- Allowed/denied flows
- Source/destination IPs
- Protocols and ports
- Traffic volume

### Alerts

**Critical Alerts**:
- VPN tunnel down
- Firewall health degraded
- High SNAT port utilization
- Unusual traffic patterns

**Warning Alerts**:
- High bandwidth utilization
- Increased denied connections
- BGP peer status changes

### Log Queries

**VPN Connection Issues**:
```kusto
AzureDiagnostics
| where Category == "TunnelDiagnosticLog"
| where status_s == "Disconnected"
| project TimeGenerated, remoteIP_s, status_s, stateChangeReason_s
```

**Firewall Denied Connections**:
```kusto
AzureDiagnostics
| where Category == "AzureFirewallNetworkRule"
| where msg_s contains "Deny"
| summarize count() by SourceIP = split(msg_s, " ")[3], DestinationIP = split(msg_s, " ")[5]
```

**NSG Flow Analysis**:
```kusto
AzureNetworkAnalytics_CL
| where SubType_s == "FlowLog"
| where FlowStatus_s == "D"  // Denied
| summarize count() by SrcIP_s, DestIP_s, DestPort_d
```

## Disaster Recovery

### Backup Procedures

1. **Configuration Backup**:
   - Export ARM templates
   - Document firewall rules
   - Save VPN device configuration
   - Backup NSG rules

2. **Recovery Procedures**:
   - Redeploy infrastructure from templates
   - Restore firewall rules
   - Reconfigure VPN connection
   - Verify connectivity

### Failover Scenarios

**VPN Gateway Failure**:
- Automatic failover to secondary instance (active-active)
- Manual failover to backup gateway (active-passive)
- Estimated RTO: 1-2 minutes

**Azure Firewall Failure**:
- Automatic failover within availability zone
- Traffic rerouted to healthy instance
- Estimated RTO: < 1 minute

## Cost Optimization

### Cost Breakdown

**Historical monthly estimate for a VpnGw1 deployment**

Use current regional pricing to size the zone-redundant gateway. [Azure VPN Gateway pricing](https://azure.microsoft.com/en-us/pricing/details/vpn-gateway/)

- VPN Gateway (VpnGw1): $140
- Azure Firewall (Standard): $900 (730 hours × $1.25)
- Azure Bastion: $140
- Log Analytics: $50-200 (based on ingestion)
- Bandwidth: Variable (outbound data transfer)

**Total**: ~$1,230-1,380/month

### Optimization Strategies

1. **Right-size VPN Gateway**: Use VpnGw1 for < 650 Mbps
2. **Azure Firewall Basic**: Consider for SMB workloads
3. **Log Retention**: Reduce retention period for cost savings
4. **Reserved Capacity**: Consider for long-term deployments
5. **Traffic Optimization**: Minimize cross-region traffic

## Compliance and Governance

### Compliance Frameworks

- **NIST**: Network segmentation, encryption, monitoring
- **PCI DSS**: Firewall rules, access controls, logging
- **HIPAA**: Encryption, audit logs, access controls
- **ISO 27001**: Security controls, risk management

### Azure Policy

**Recommended Policies**:
- Require NSGs on all subnets
- Enforce diagnostic settings
- Require encryption in transit
- Restrict public IP assignments
- Require Azure Firewall for internet egress

## Best Practices

### Network Design

1. **Subnet Sizing**: Plan for growth, use /24 or larger
2. **Address Space**: Avoid overlapping with on-premises
3. **Route Tables**: Explicit routes for all traffic
4. **NSG Rules**: Deny by default, allow explicitly

### Security

1. **Least Privilege**: Minimal firewall rules
2. **Segmentation**: Separate tiers with subnets
3. **Monitoring**: Enable all diagnostic logs
4. **Updates**: Keep VPN device firmware current

### Operations

1. **Documentation**: Maintain network diagrams
2. **Change Management**: Test changes in non-prod
3. **Runbooks**: Document common procedures
4. **Training**: Ensure team understands architecture

## Troubleshooting Guide

### VPN Connection Issues

**Symptom**: VPN tunnel not establishing

**Checks**:
1. Verify on-premises VPN device configuration
2. Check shared key matches
3. Verify public IP is correct
4. Review IKE/IPsec parameters
5. Check firewall rules on-premises

**Resolution**:
```bash
# Reset VPN connection
az network vpn-connection reset \
  --name vpn-connection \
  --resource-group rg-secure-hybrid

# View diagnostics
az network vpn-connection show \
  --name vpn-connection \
  --resource-group rg-secure-hybrid
```

### Connectivity Issues

**Symptom**: Cannot reach resources across VPN

**Checks**:
1. Verify route tables
2. Check NSG rules
3. Review firewall rules
4. Test with Network Watcher

**Resolution**:
```bash
# Test connectivity
az network watcher test-connectivity \
  --source-resource <vm-id> \
  --dest-address <destination-ip> \
  --dest-port 443

# Check effective routes
az network nic show-effective-route-table \
  --name <nic-name> \
  --resource-group <rg-name>
```

### Performance Issues

**Symptom**: Slow VPN performance

**Checks**:
1. Check VPN Gateway metrics
2. Review bandwidth utilization
3. Verify MTU settings
4. Check for packet loss

**Resolution**:
- Upgrade VPN Gateway SKU
- Enable BGP for optimal routing
- Adjust MTU on VPN device
- Consider ExpressRoute for higher bandwidth

## Future Enhancements

### Potential Improvements

1. **ExpressRoute**: Private connectivity for higher bandwidth
2. **Virtual WAN**: Simplified hub-spoke management
3. **Azure Firewall Manager**: Centralized policy management
4. **DDoS Protection Standard**: Enhanced DDoS mitigation
5. **Private Link**: Private connectivity to PaaS services

### Scalability Considerations

1. **Multiple VPN Tunnels**: Support for multiple sites
2. **Hub-Spoke Topology**: Scale with additional spokes
3. **Azure Virtual WAN**: Global transit architecture
4. **ExpressRoute**: Dedicated private connectivity

## References

- [Azure VPN Gateway Documentation](https://learn.microsoft.com/en-us/azure/vpn-gateway/)
- [Azure Firewall Documentation](https://learn.microsoft.com/en-us/azure/firewall/)
- [Network Security Best Practices](https://learn.microsoft.com/en-us/azure/security/fundamentals/network-best-practices)
- [Hub-Spoke Network Topology](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke)
- [Network DMZ Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz)