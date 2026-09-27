# Architecture: Azure DNS Private Resolver

## Pattern Reference

- **Source**: [Azure DNS Private Resolver](https://learn.microsoft.com/en-us/azure/dns/dns-private-resolver-overview)
- **Category**: Networking / DNS
- **Pattern ID**: #43

## Components

| Resource | Purpose |
|----------|---------|
| DNS Private Resolver | Managed DNS resolver — no custom DNS VMs required |
| Inbound Endpoint | Private IP that on-premises clients forward queries to |
| Outbound Endpoint | Forwards Azure DNS queries to on-premises DNS servers |
| DNS Forwarding Ruleset | Per-domain conditional forwarding rules |
| VNet Link | Attaches ruleset to VNets needing forwarding |
| Log Analytics | Operational log aggregation |

## DNS Resolution Flow

```
On-Premises Client
  └── DNS Query (corp.contoso.com)
       └── Forwarded to Inbound Endpoint IP (10.0.1.x)
            └── DNS Private Resolver
                 └── Outbound Endpoint → On-Premises DNS (192.168.1.1:53)
                      └── Response returned to client

Azure VM
  └── DNS Query (corp.contoso.com)
       └── Azure DNS (168.63.129.16)
            └── DNS Forwarding Ruleset (linked via VNet)
                 └── Outbound Endpoint → On-Premises DNS
```

## Subnet Requirements

DNS resolver endpoints require dedicated subnets with `Microsoft.Network/dnsResolvers` delegation:
- Inbound: minimum /28 (16 IPs), isolated subnet only
- Outbound: minimum /28 (16 IPs), isolated subnet only

## Forwarding Rules

| Rule | Domain | Target |
|------|--------|--------|
| `rule-onprem-domain` | `corp.contoso.com.` | on_premises_dns_servers:53 |

Additional rules can be added for other on-premises domains — one `azurerm_private_dns_resolver_forwarding_rule` resource per domain.

## Spoke VNet Integration

To link spoke VNets to the forwarding ruleset:
```hcl
resource "azurerm_private_dns_resolver_virtual_network_link" "spoke1" {
  name                      = "vnetlink-spoke1"
  dns_forwarding_ruleset_id = azurerm_private_dns_resolver_dns_forwarding_ruleset.main.id
  virtual_network_id        = azurerm_virtual_network.spoke1.id
}
```

## CAF Tag Mapping

| Tag | Value |
|-----|-------|
| Environment | var.environment |
| Workload | var.project_name |
| ManagedBy | Terraform / Bicep |
| Owner | var.owner |
| CostCenter | var.cost_center |
| DataClassification | Internal |
