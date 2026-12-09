# Architecture Design Notes — Zero Trust Network with Azure Firewall Premium

**Category**: Security  
**Pattern**: Zero Trust Network Architecture  
**Source**: [Zero-trust network for web applications with Azure Firewall and Application Gateway](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)  
**Status**: Implemented ✅  

---

## 1. Design Goals

This architecture addresses the following security objectives:

1. **Zero Trust posture**: No implicit trust based on network location. Every traffic flow is explicitly inspected and authorized.
2. **North-south inspection**: All outbound internet traffic passes through Azure Firewall Premium for application-layer filtering.
3. **East-west inspection**: Future spoke-to-spoke traffic can be routed through the hub Firewall via the shared route table.
4. **IDPS**: Deep-packet inspection against Microsoft's threat intelligence signature database.
5. **Defence-in-depth**: NSGs at subnet level + UDR route enforcement + Firewall policy = three independent control points.
6. **Least privilege management access**: Azure Bastion eliminates VM public IPs; managed identity eliminates service principal credentials.

---

## 2. Component Architecture

### 2.1 Azure Firewall Premium

Azure Firewall Premium is selected over Standard for three reasons:

| Feature | Standard | Premium |
|---------|---------|---------|
| Application/Network/NAT rules | ✅ | ✅ |
| Threat Intelligence | ✅ | ✅ |
| IDPS | ❌ | ✅ |
| TLS Inspection | ❌ | ✅ |
| URL Filtering | ❌ | ✅ |
| Web categories | ❌ | ✅ |

**IDPS mode decision matrix**:

| Environment | Recommended Mode | Rationale |
|-------------|-----------------|-----------|
| Development | `Alert` | Build log baseline; avoid blocking legitimate traffic |
| Staging | `Alert` | Validate production ruleset |
| Production (initial) | `Alert` | Tune signatures, create exceptions |
| Production (mature) | `Deny` | Active blocking after false-positive baseline established |

**Firewall SKU recommendation by environment**:

```
Production  → Premium  (IDPS + TLS Inspection)
Staging     → Standard (cost reduction; full rule testing possible)
Dev/Test    → Basic    (simple allow/deny rules only; no IDPS)
```

### 2.2 Firewall Policy Hierarchy

```
Firewall Policy (afwp-*)
└─ Rule Collection Group: rcg-baseline (priority 100)
   ├─ Application Rule Collection: arc-allow-windows-update (priority 200)
   │   └─ AllowWindowsUpdate — FQDN-based HTTPS/HTTP
   ├─ Application Rule Collection: arc-allow-azure-monitor (priority 210)
   │   └─ AllowAzureMonitor — Log Analytics, OMS, Azure Automation FQDNs
   ├─ Network Rule Collection: nrc-allow-dns (priority 100)
   │   └─ AllowDNS — UDP/TCP port 53 to Azure DNS + Cloudflare
   └─ Network Rule Collection: nrc-allow-ntp (priority 110)
       └─ AllowNTP — UDP port 123 to time.windows.com
```

Default implicit deny applies to all other traffic. Extend by adding new rule collections (each with a unique priority) or adding rules to existing collections.

### 2.3 DNS Architecture

With `enable_dns_proxy = true`:

```
VM / Container
    │ DNS query
    ▼
Firewall DNS Proxy (168.63.129.16 forwarded)
    │
    ▼
Azure Recursive DNS (168.63.129.16)
```

**Why DNS Proxy matters**: Firewall application rules using FQDNs require the Firewall to resolve the domain and see what IP it maps to. Without DNS proxy, the Firewall cannot correlate IP addresses in network rules with FQDNs. With DNS proxy enabled, all workload DNS queries go through the Firewall, which caches the IP→FQDN mapping for rule evaluation.

### 2.4 TLS Inspection Architecture (optional)

When `enable_tls_inspection = true`:

```
Client → TLS connection → Azure Firewall
                              │
                              ├─ Terminates inbound TLS using CA cert from Key Vault
                              ├─ Inspects decrypted payload (IDPS, URL, web categories)
                              └─ Re-encrypts and forwards to destination
```

**CA Certificate Requirements**:
- The CA certificate must be imported into Key Vault as a certificate object
- The CA certificate must be distributed to all client trust stores before enabling
- Production deployments must use an enterprise PKI CA, not a self-signed certificate
- Certificate renewal must be managed before expiry (Key Vault rotation policy supported)

### 2.5 User Defined Routes (UDR)

```
Workload/Management subnet
    │ All traffic (0.0.0.0/0)
    ▼
Azure Firewall private IP
    │ After policy evaluation
    ▼
Internet / Destination
```

The route table disables BGP propagation (`disable_bgp_route_propagation = true`) to prevent on-premises routes from bypassing the Firewall when a VPN/ExpressRoute Gateway is added.

**Important**: The AzureFirewallSubnet must NOT have a user-defined route pointing back to the Firewall — this creates an asymmetric routing loop. The Management subnet has its own routing handled by the Firewall management plane.

### 2.6 Network Security Group Design

**NSG: nsg-workload** (workload subnet)
| Rule | Priority | Direction | Action | Source | Destination | Port |
|------|---------|-----------|--------|--------|-------------|------|
| AllowAzureLoadBalancer | 100 | Inbound | Allow | AzureLoadBalancer | * | * |
| DenyAllInbound | 4096 | Inbound | Deny | * | * | * |

All inbound traffic denied — resources in the workload subnet can only receive traffic from the Azure Load Balancer health probe. North-south application traffic is intended to enter through a load balancer inside the VNet, not directly from the internet.

**NSG: nsg-management** (management subnet)
| Rule | Priority | Direction | Action | Source | Destination | Port |
|------|---------|-----------|--------|--------|-------------|------|
| AllowBastionInbound | 100 | Inbound | Allow | BastionSubnet | ManagementSubnet | 22, 3389 |
| DenyInternetInbound | 4096 | Inbound | Deny | Internet | * | * |

Management VMs are only reachable from Azure Bastion (browser-based RDP/SSH). Direct internet access is blocked.

### 2.7 Azure Bastion

Azure Bastion Basic SKU provides:
- Browser-based RDP (TCP 3389) and SSH (TCP 22) over HTTPS
- No VM public IPs required
- Session logging (when Standard SKU and diagnostics enabled)

Standard SKU adds: native client support, IP-based connections, custom ports, shareable links.

**Bastion NSG requirements**: The AzureBastionSubnet requires specific NSG rules (inbound 443 from GatewayManager, 8080/5701 from VirtualNetwork; outbound 22/3389 to VirtualNetwork, 443 to AzureCloud). The current implementation relies on the no-NSG default for the Bastion subnet — consider adding an explicit NSG for production.

---

## 3. Naming Convention

All resources follow CAF naming pattern: `<abbreviation>-<workload>-<environment>-<suffix>`

| Resource Type | CAF Abbreviation | Example |
|--------------|-----------------|---------|
| Resource Group | `rg` | `rg-ztfirewall-prod-abc123` |
| Virtual Network | `vnet` | `vnet-hub-ztfirewall-prod-abc123` |
| Azure Firewall | `afw` | `afw-ztfirewall-prod-abc123` |
| Firewall Policy | `afwp` | `afwp-ztfirewall-prod-abc123` |
| Public IP | `pip` | `pip-afw-ztfirewall-prod-abc123` |
| Azure Bastion | `bas` | `bas-ztfirewall-prod-abc123` |
| Key Vault | `kv` | `kv-ztfirewall-prod-abc123` |
| Log Analytics | `log` | `log-ztfirewall-prod-abc123` |
| NSG | `nsg` | `nsg-workload-ztfirewall-prod-abc123` |
| Route Table | `rt` | `rt-ztfirewall-prod-abc123` |
| Managed Identity | `id` | `id-ztfirewall-prod-abc123` |

---

## 4. CAF Tagging Strategy

All resources receive the mandatory 6-tag set:

| Tag | Value | Source |
|-----|-------|--------|
| `Environment` | `dev` / `staging` / `prod` | `var.environment` |
| `Workload` | Project slug | `var.project_name` |
| `ManagedBy` | `Terraform` / `Bicep` | Hardcoded per IaC tool |
| `Owner` | Team name | `var.owner` (default: `Security-Team`) |
| `CostCenter` | Cost centre code | `var.cost_center` (default: `Security`) |
| `DataClassification` | `Confidential` | Hardcoded (network security hub handles confidential traffic) |

Additional tags can be merged via the `var.tags` map.

---

## 5. Security Controls Inventory

| Control | Implementation | CAF Pillar |
|---------|--------------|------------|
| Network traffic inspection | Azure Firewall Premium | Security |
| IDPS | Firewall Policy intrusion_detection | Security |
| Default-deny egress | Implicit deny in Firewall Policy | Security |
| Subnet isolation | NSGs with explicit deny-all | Security |
| Forced tunnelling | UDR 0.0.0.0/0 → Firewall | Security |
| No VM public IPs | Azure Bastion for management access | Security |
| Secret management | Key Vault Premium, RBAC, purge-protected | Security |
| Certificate management | Key Vault certificate lifecycle | Security |
| Audit logging | Diagnostic settings on all resources | Operational Excellence |
| Traffic analytics | NSG Flow Logs + Traffic Analytics | Operational Excellence |
| Threat intelligence | Azure Firewall built-in threat intel | Security |
| Managed identity | User-assigned identity for Key Vault access | Security |
| Zone redundancy | Availability zones 1+2+3 | Reliability |
| Health monitoring | Metric alert on FirewallHealth | Operational Excellence |

---

## 6. Integration Patterns

### 6.1 Hub-Spoke Integration

```
Hub VNet (this pattern)
├─ Peer → Spoke A (app workloads)
│    └─ UDR: 0.0.0.0/0 → hub Firewall private IP
├─ Peer → Spoke B (data platform)
│    └─ UDR: 0.0.0.0/0 → hub Firewall private IP
└─ Peer → Spoke C (AKS cluster)
     └─ UDR: 0.0.0.0/0 → hub Firewall private IP
```

Use the `hub_vnet_id` and `firewall_private_ip` outputs when configuring spoke resources.

### 6.2 Combining with Application Gateway WAF

For internet-facing HTTP/S workloads, the recommended topology is:

```
Internet → Application Gateway (WAF) → Azure Firewall → Backend workload
```

Layer 7 WAF on Application Gateway handles HTTP attack patterns (SQLi, XSS, etc.). Azure Firewall handles network-layer filtering, IDPS, and east-west isolation.

### 6.3 Combining with Azure Front Door

For global HTTP/S distribution:

```
Internet → Azure Front Door (WAF) → Private Origin → Azure Firewall → Backend
```

Front Door WAF handles edge protection. The Firewall protects origin servers from non-Front-Door traffic.

---

## 7. Operational Playbook

### 7.1 Investigating Blocked Traffic

```kusto
// Azure Firewall — denied application rules
AzureDiagnostics
| where Category == "AzureFirewallApplicationRule"
| where msg_s contains "Deny"
| project TimeGenerated, msg_s, sourcePort_s, protocol_s
| order by TimeGenerated desc
```

```kusto
// Azure Firewall — IDPS alerts
AzureDiagnostics
| where Category == "AZFWIdpsSignature"
| project TimeGenerated, SignatureId_s, Description_s, Action_s, SourceIp_s, DestinationIp_s
| order by TimeGenerated desc
```

```kusto
// Top talkers in NSG Flow Logs
AzureNetworkAnalytics_CL
| where SubType_s == "FlowLog"
| summarize BytesSent=sum(BytesSentByPublicIp_d) by SrcIP_s
| top 20 by BytesSent
```

### 7.2 Adding New Application Rules

Extend the `rcg-baseline` rule collection group in Terraform:

```hcl
application_rule_collection {
  name     = "arc-allow-my-saas"
  priority = 300
  action   = "Allow"

  rule {
    name             = "AllowMySaaS"
    source_addresses = [var.workload_subnet_prefix]
    destination_fqdns = ["*.myapp.com"]
    protocols {
      port = "443"
      type = "Https"
    }
  }
}
```

### 7.3 Enabling IDPS Deny Mode

After reviewing `AZFWIdpsSignature` logs for 2+ weeks and suppressing false positives:

```hcl
# variables.tf
variable "idps_mode" {
  default = "Deny"
}
```

Or set `idps_mode = "Deny"` in `terraform/terraform.tfvars`.

---

## 8. Known Limitations

| Limitation | Impact | Mitigation |
|-----------|--------|-----------|
| Firewall Premium cost | ~$875/month base | Use Standard in dev/test |
| SNAT port exhaustion | Outbound connections limited per PIP | Add additional Public IPs to Firewall |
| TLS inspection latency | +5-10ms per connection | Only inspect high-risk categories |
| Self-signed CA cert | Not trusted by endpoints | Import enterprise CA for production |
| No spoke VNets in scope | Pattern is hub-only | Extend by peering spoke VNets |
| No VPN/ExpressRoute | Hybrid connectivity not included | Add virtual network gateway |
| Bastion Basic — no recording | Session logs not captured | Upgrade to Standard for recording |

---

## 9. References

- [Azure Firewall Premium features](https://learn.microsoft.com/en-us/azure/firewall/premium-features)
- [Zero Trust network access with Azure Firewall](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)
- [Azure Firewall Premium IDPS signature categories](https://learn.microsoft.com/en-us/azure/firewall/premium-features#idps)
- [Firewall policy rule sets](https://learn.microsoft.com/en-us/azure/firewall/policy-rule-sets)
- [CAF Security baseline — Azure network security](https://learn.microsoft.com/en-us/security/benchmark/azure/baselines/azure-network-security-group-security-baseline)
- [Hub-spoke topology in Azure](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke)
- [Azure DDoS Protection overview](https://learn.microsoft.com/en-us/azure/ddos-protection/ddos-protection-overview)
- [CAF Naming convention](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
