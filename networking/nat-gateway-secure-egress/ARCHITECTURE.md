# Architecture Notes: Azure NAT Gateway Secure Egress

## Design Decisions

### NAT Gateway vs Instance-Level Public IPs

| Approach | Pros | Cons |
|---|---|---|
| Per-VM public IP | Simple | Exposed to inbound, non-deterministic SNAT |
| Load Balancer SNAT | Shared ports across pool | Port exhaustion risk, non-deterministic |
| **NAT Gateway** | Dedicated 64k ports/IP, static egress | Egress-only (no inbound) |

NAT Gateway is the recommended pattern for any private workload that needs deterministic outbound internet connectivity without exposing attack surface.

### Public IP Prefix

A `/31` prefix (2 IPs) is provisioned as the primary egress range. External partners can allowlist the **prefix CIDR** rather than individual IPs — when you scale to more IPs within the prefix, the partner allowlist doesn't change.

Prefix sizing guidance:
- `/31` = 2 IPs → up to 129,024 concurrent SNAT ports
- `/30` = 4 IPs → up to 258,048 concurrent SNAT ports
- `/28` = 16 IPs → up to 1,032,192 concurrent SNAT ports

### Zone Placement

The Standard NAT Gateway in this starter is zonal. This pattern places the gateway in zone 1 with the workload subnet unzoned. For zone-resilient egress in production, deploy three NAT Gateways (one per zone) each in a zone-specific subnet:

```
Zone 1: snet-workload-z1 → NAT GW z1 → PIP z1
Zone 2: snet-workload-z2 → NAT GW z2 → PIP z2
Zone 3: snet-workload-z3 → NAT GW z3 → PIP z3
```

### NSG Strategy

```
Workload NSG rules (priority order):
  100 Allow VirtualNetwork Inbound  (east-west within VNet)
  200 Deny  Internet      Inbound   (blocks all external inbound)
  65000 Allow VirtualNetwork (default)
  65001 Allow AzureLoadBalancer (default)
  65500 Deny All (default)
```

Outbound is unrestricted at the NSG level — NAT Gateway handles SNAT for all egress. Add Azure Firewall + UDR (`0.0.0.0/0 → Firewall`) to enforce FQDN-level egress policy.

### Private Windows instance

The optional VM uses the workload subnet and NAT Gateway for internet egress. Inbound checks run at the subnet and NIC. The subnet permits VNet traffic, while the VM NIC admits TCP 3389 from the Bastion CIDR at priority 100 and denies all other inbound flows at priority 110. Other workloads on the subnet retain their existing rules. The VM has no public IP. Operators reach Bastion via TLS and sign in to Windows using RDP from inside the VNet.

Zone 1 contains both the VM and its persistent data disk. The Generation 2 Windows Server 2025 image uses Trusted Launch and managed boot diagnostics. The VM's system-assigned identity receives no workload permissions by default. The OS disk and attached data disk use Premium SSD. The data disk starts unformatted. A single VM can be unavailable during repair or failure. Choose Azure Backup retention, restore testing, guest monitoring and any zone-redundant application design according to the workload. [Microsoft single-VM reference](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/windows-vm)

### Traffic Analytics

Terraform can retain previously deployed NSG flow logs with Traffic Analytics (10-minute intervals). New deployments omit retired NSG flow logging. KQL queries in Log Analytics enable:
- Top talkers by destination IP
- Unusual egress volume alerts
- Denied inbound connection attempts
- Protocol distribution

Sample query for top egress destinations:
```kql
AzureNetworkAnalytics_CL
| where SubType_s == "FlowLog" and FlowDirection_s == "O"
| summarize Bytes = sum(OutboundBytes_d) by DestPublicIPs_s
| top 10 by Bytes desc
```

## Integration Patterns

### With Azure Firewall

```
Workload VM
  → UDR: 0.0.0.0/0 → Azure Firewall (private IP)
  → Firewall FQDN rules allow/deny
  → Firewall routes permitted traffic out via NAT Gateway
```

### With AKS

Associate the workload subnet with NAT Gateway before creating the AKS node pool. AKS nodes in that subnet automatically use NAT Gateway for all outbound traffic — no `loadBalancer` outbound type needed.

```hcl
resource "azurerm_kubernetes_cluster" "main" {
  network_profile {
    outbound_type = "userAssignedNATGateway"
  }
}
```

### With Private Endpoints

Private Endpoints in the workload subnet bypass NAT Gateway for traffic to Azure PaaS services (resolved via private DNS). NAT Gateway only applies to internet-bound traffic — no conflicts.

## Security Hardening Checklist

- [ ] Enable Azure Firewall and route all egress through it before NAT Gateway
- [ ] Add DDoS Network Protection plan to the VNet (for Bastion PIP and any other PIPs)
- [ ] Upgrade Bastion to Standard SKU for native client and IP-based connection
- [ ] Set an appropriate retention period when migrating to virtual network flow logs
- [ ] Set up Log Analytics alert: `BytesOut > threshold` per 5 minutes for data exfiltration detection
- [ ] Apply Azure Policy: deny deployment of public IPs on workload subnets

## References

- [NAT Gateway design overview](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-gateway-design)
- [SNAT with NAT Gateway](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-gateway-snat)
- [Integrate NAT Gateway with Azure Firewall](https://learn.microsoft.com/en-us/azure/firewall/integrate-with-nat-gateway)
- [AKS outbound type: userAssignedNATGateway](https://learn.microsoft.com/en-us/azure/aks/nat-gateway)
- [NSG Flow Logs with Traffic Analytics](https://learn.microsoft.com/en-us/azure/network-watcher/traffic-analytics)
