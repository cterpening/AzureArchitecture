# Zero Trust Network Architecture with Azure Firewall Premium

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

This pattern deploys a Zero Trust network hub in Azure built around **Azure Firewall Premium** with Intrusion Detection and Prevention System (IDPS), DNS proxy, and optional TLS inspection. It enforces the Zero Trust principle of "never trust, always verify" at the network layer: all east-west and north-south traffic is inspected and explicitly permitted by firewall policy rules. No implicit trust is extended based on network location alone.

**Source**: [Zero-trust network for web applications with Azure Firewall and Application Gateway](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)

**Category**: security

**Status**: Implemented ✅

---

## Architecture

```
                        ┌─────────────────────────────────────────────────────┐
                        │         Hub Virtual Network  10.0.0.0/16            │
                        │                                                      │
Internet ──────────────▶│  AzureFirewallSubnet      Azure Firewall Premium    │
                        │  10.0.1.0/26              (IDPS + DNS Proxy)        │
                        │                              │                       │
                        │  AzureFirewallManagement     │  Firewall Policy      │
                        │  Subnet 10.0.1.64/26         │  + Rule Collections  │
                        │                              │                       │
                        │  AzureBastionSubnet     Azure Bastion               │
                        │  10.0.2.0/26            (secure RDP/SSH)            │
                        │                              │                       │
                        │  snet-workload  ◀────────────┘  (UDR → FW)          │
                        │  10.0.3.0/24    NSG: deny-all inbound               │
                        │                                                      │
                        │  snet-management              (UDR → FW)            │
                        │  10.0.4.0/24    NSG: bastion-only inbound           │
                        │                                                      │
                        │  Key Vault (Premium, purge-protected)               │
                        │  Log Analytics Workspace                             │
                        │  Network Watcher + NSG Flow Logs                    │
                        └─────────────────────────────────────────────────────┘
```

The hub enforces zero trust at the network layer:
1. **All outbound traffic** from workload and management subnets is routed to Azure Firewall via User Defined Routes (UDR).
2. **Firewall Policy** explicitly permits only named FQDNs and IPs — all other traffic is denied by default.
3. **IDPS** inspects traffic for known attack signatures, alerting (or blocking in Deny mode).
4. **NSGs** provide subnet-level defence-in-depth: workload subnet denies all inbound; management subnet only allows Bastion.
5. **Azure Bastion** provides browser-based RDP/SSH without exposing VM public IPs.

### Core Components

| Component | Purpose |
|-----------|---------|
| **Azure Firewall Premium** | Network traffic inspection, IDPS, DNS proxy, optional TLS inspection |
| **Firewall Policy** | Centralised rule management (application, network, NAT rules) |
| **Hub VNet** | Central network hub; spoke VNets peer to it |
| **UDR (Route Table)** | Forces all traffic through the Firewall private IP |
| **NSGs** | Subnet-level ingress controls as defence-in-depth |
| **Azure Bastion** | Secure jump access without VM public IPs |
| **Key Vault (Premium)** | Certificate storage for TLS inspection CA |
| **Log Analytics** | Centralised firewall logs, network flow logs, IDPS events |
| **Network Watcher + Flow Logs** | Traffic analytics for threat hunting and compliance |
| **Managed Identity** | Key Vault and Log Analytics access without stored secrets |

### Key Design Decisions

- **Azure Firewall Premium** (not Standard) is required for IDPS and TLS inspection. Standard can be used to reduce cost in dev/test.
- **Firewall Management Subnet** is provisioned to support forced-tunneling and management traffic separation.
- **DDoS Protection Plan** is optional (flag `enable_ddos_protection`). At ~$2,944/month it is recommended for production internet-facing deployments only.
- **TLS Inspection** (`enable_tls_inspection`) is disabled by default because it requires a CA certificate. The Bicep/Terraform supports it via the Key Vault certificate resource when enabled.
- **NSGs as defence-in-depth**: the Firewall is the primary control; NSGs catch misconfigurations before traffic reaches the Firewall.
- **User-assigned managed identity** grants the Firewall Policy access to Key Vault for TLS certificates — no stored credentials.

---

## Deployed Resources

| Resource | Type | Purpose |
|----------|------|---------|
| Resource Group | `Microsoft.Resources/resourceGroups` | Container for all resources |
| Hub VNet | `Microsoft.Network/virtualNetworks` | Central hub network |
| AzureFirewallSubnet | Subnet | Required Azure-named subnet for Firewall data plane |
| AzureFirewallManagementSubnet | Subnet | Required Azure-named subnet for Firewall management |
| snet-workload | Subnet | General compute workloads |
| snet-management | Subnet | Jump servers / management VMs |
| AzureBastionSubnet | Subnet | Azure Bastion (conditional) |
| NSG (workload) | `Microsoft.Network/networkSecurityGroups` | Deny-all inbound with LB exception |
| NSG (management) | `Microsoft.Network/networkSecurityGroups` | Bastion-only inbound |
| Route Table | `Microsoft.Network/routeTables` | UDR forcing 0.0.0.0/0 through Firewall |
| Azure Firewall Premium | `Microsoft.Network/azureFirewalls` | Core inspection engine |
| Firewall Policy | `Microsoft.Network/firewallPolicies` | Rule hierarchy + IDPS config |
| Firewall PIP | `Microsoft.Network/publicIPAddresses` | Firewall egress IP (zone-redundant) |
| Firewall Mgmt PIP | `Microsoft.Network/publicIPAddresses` | Firewall management plane IP |
| Azure Bastion | `Microsoft.Network/bastionHosts` | Secure RDP/SSH (conditional) |
| Bastion PIP | `Microsoft.Network/publicIPAddresses` | Bastion public IP (conditional) |
| Key Vault Premium | `Microsoft.KeyVault/vaults` | TLS CA certificates + secrets |
| Log Analytics Workspace | `Microsoft.OperationalInsights/workspaces` | Centralised logging |
| Network Watcher | `Microsoft.Network/networkWatchers` | Flow log collection |
| Storage Account | `Microsoft.Storage/storageAccounts` | NSG Flow Log storage |
| NSG Flow Log | `Microsoft.Network/networkWatchers/flowLogs` | Traffic analytics |
| User-Assigned Identity | `Microsoft.ManagedIdentity/userAssignedIdentities` | Key Vault and Log Analytics access |
| Action Group | `Microsoft.Insights/actionGroups` | Alert delivery |
| Metric Alert | `Microsoft.Insights/metricAlerts` | Firewall health monitoring |

---

## Prerequisites

- Azure subscription with at minimum **Network Contributor** and **Key Vault Administrator** roles, plus **Contributor** for resource group creation
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.50
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.0 (for Terraform deployment)
- [Bicep CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/install) (for Bicep deployment)
- Azure Firewall Premium is available in all regions that support Availability Zones; verify regional availability before deployment
- For TLS inspection: a root/intermediate CA certificate in PFX format ready to import into Key Vault

---

## Deployment

### Using Terraform

```bash
# 1. Navigate to the solution folder
cd security/zero-trust-network-firewall/terraform

# 2. Copy and edit the variables file
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — at minimum set project_name

# 3. Initialize and validate
terraform init -backend=false
terraform fmt
terraform validate

# 4. Review the plan
terraform plan

# 5. Deploy
terraform apply
```

### Using Bicep

```bash
# 1. Create a resource group
az group create --name rg-ztfirewall-prod --location eastus

# 2. Copy and edit the parameters file
cp bicep/parameters.example.json bicep/parameters.json
# Edit bicep/parameters.json

# 3. Preview the deployment
az deployment group what-if \
  --resource-group rg-ztfirewall-prod \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json

# 4. Deploy
az deployment group create \
  --resource-group rg-ztfirewall-prod \
  --template-file bicep/main.bicep \
  --parameters bicep/parameters.json
```

---

## Configuration

### Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `project_name` | Resource naming prefix (max 12 chars) | *(required)* |
| `environment` | `dev`, `staging`, or `prod` | `dev` |
| `location` | Azure region | `eastus` |
| `firewall_sku_tier` | `Basic`, `Standard`, or `Premium` | `Premium` |
| `enable_idps` | Enable IDPS (Premium only) | `true` |
| `idps_mode` | `Off`, `Alert`, or `Deny` | `Alert` |
| `enable_tls_inspection` | Enable TLS inspection (requires CA cert) | `false` |
| `enable_dns_proxy` | Enable DNS proxy for FQDN rules | `true` |
| `enable_bastion` | Deploy Azure Bastion | `true` |
| `enable_ddos_protection` | Deploy DDoS Protection Plan | `false` |
| `firewall_availability_zones` | AZ list for zone-redundancy | `["1","2","3"]` |
| `log_retention_days` | Log Analytics retention | `90` |

### Spoke VNet Peering

After deploying the hub, peer spoke VNets and associate their subnets with the route table to force traffic through the Firewall:

```hcl
resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "peer-spoke-to-hub"
  resource_group_name          = azurerm_resource_group.spoke.name
  virtual_network_name         = azurerm_virtual_network.spoke.name
  remote_virtual_network_id    = module.hub.hub_vnet_id
  allow_forwarded_traffic      = true
  allow_gateway_transit        = false
  use_remote_gateways          = false
}
```

### Enabling TLS Inspection

1. Set `enable_tls_inspection = true` and `firewall_sku_tier = "Premium"`.
2. The template creates a self-signed CA certificate in Key Vault for development use.
3. For production, import your enterprise CA certificate into Key Vault and reference it.
4. Deploy root CA certificate to all endpoints that will be inspected.

### Switching from Premium to Standard (cost reduction)

For non-production environments, set `firewall_sku_tier = "Standard"`. IDPS and TLS inspection are not available on Standard tier, so `enable_idps` and `enable_tls_inspection` are automatically ignored.

---

## Customization

- **Additional rule collections**: Add `azurerm_firewall_policy_rule_collection_group` resources or extend the `rcg-baseline` resource to allow specific application traffic.
- **Spoke VNet integration**: Create spoke VNets, peer them to the hub, and use the exported `firewall_private_ip` as the next hop in spoke route tables.
- **Private DNS Zones**: Associate private DNS zones with the hub VNet for private endpoint name resolution through the Firewall DNS proxy.
- **Forced tunnelling**: If on-premises traffic must be routed through the hub, configure VPN/ExpressRoute and BGP routing to propagate routes through the Management subnet.

---

## Operational Considerations

- **Scaling**: Azure Firewall auto-scales based on traffic load within the deployment region. No manual scaling required.
- **High Availability**: Deploying across three availability zones (default) provides 99.99% SLA for zone-redundant SKU. The Firewall Management Subnet holds management traffic separate from data plane.
- **Disaster Recovery**: For multi-region deployments, deploy a second hub in a paired region. Route tables and peerings must be replicated.
- **Key Metrics to Monitor**:
  - `FirewallHealth` (should be 100%; alert fires at < 90%)
  - `Throughput` (approaching SKU limit triggers auto-scale)
  - `SNATPortUtilization` (> 80% signals SNAT exhaustion — add additional PIPs)
  - IDPS alert count via `AZFWIdpsSignature` log category
- **Rule tuning**: Start IDPS in `Alert` mode, review logs in Log Analytics, then switch to `Deny` once noise is identified and suppressed.

---

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $46.92 | $1,427.15 | $17,125.80 |
| Including example usage | $47.31 | $1,438.94 | $17,267.26 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


| Component | Estimated Monthly Cost (East US) |
|-----------|----------------------------------|
| Azure Firewall Premium (base) | ~$875/month |
| Azure Firewall Premium (data processed @ $0.016/GB) | Varies |
| Log Analytics (90-day retention, 5 GB/day) | ~$120/month |
| Azure Bastion Basic | ~$140/month |
| DDoS Protection Plan (optional) | ~$2,944/month |
| Public IPs (x3) | ~$11/month |
| **Total (without DDoS)** | **~$1,150/month** |

**Optimization Tips**:
- Use Firewall Standard ($312/month base) in dev/test — loses IDPS and TLS inspection
- Disable Azure Bastion in dev/test (use JIT VM access instead)
- Enable DDoS Protection only for production internet-facing workloads
- Use Log Analytics commitment tiers if ingestion exceeds 100 GB/day

---

## Security Considerations

- **Identity**: User-assigned managed identity holds Key Vault permissions; no service principal secrets or connection strings used.
- **Network**: All subnet traffic forced through Firewall via UDR. NSGs provide defence-in-depth at subnet boundary. Internet inbound has no open path (Bastion-only for management access).
- **Secrets**: Key Vault uses Premium SKU with purge protection, RBAC authorization, and `networkAcls.defaultAction = Deny` (Azure services bypass only).
- **Encryption**: Azure Firewall Premium encrypts all TLS traffic it proxies when TLS inspection is enabled. Key Vault enforces TLS 1.2+. Storage Account enforces TLS 1.2.
- **Logging**: Comprehensive firewall logs including application rules, network rules, IDPS signatures, and threat intel fed to Log Analytics. NSG flow logs with Traffic Analytics enabled.

### CAF Compliance

| Pillar | Score | Notes |
|--------|-------|-------|
| Security | 95% | IDPS, TLS inspection, RBAC, purge-protected Key Vault, NSGs |
| Reliability | 85% | Zone-redundant Firewall; add ExpressRoute/VPN for full DR |
| Operational Excellence | 90% | Full diagnostic logging, metric alerts, traffic analytics |
| Performance Efficiency | 80% | Auto-scaling Firewall; tune rule collections to minimize latency |
| Cost Optimization | 75% | Premium SKU justified for production; Standard for dev/test |

---

## Known Gaps

- [ ] **VPN/ExpressRoute Gateway**: Not included in this pattern. Add `azurerm_virtual_network_gateway` for hybrid connectivity.
- [ ] **Private DNS Zones**: Not pre-configured. Add private DNS zones for Azure PaaS services when private endpoints are used.
- [ ] **Spoke VNets**: The hub is the foundation; spoke VNets are out of scope for this pattern and must be added separately.
- [ ] **Web Application Firewall (WAF)**: For HTTP(S) workloads, combine this hub with Azure Application Gateway WAF or Azure Front Door WAF in front of the Firewall.
- [ ] **Azure Policy**: Initiative for network compliance (NSG flow log enablement, Firewall required) not included.
- [ ] **TLS inspection in production**: Self-signed CA certificate is for dev/test only. Production deployments must use a trusted enterprise CA.

---

## Next Steps

- [ ] Deploy spoke VNets and peer to the hub, associating workload subnets with the exported route table
- [ ] Add VPN Gateway or ExpressRoute for hybrid connectivity
- [ ] Tune IDPS signatures — switch to `Deny` mode after baseline is established
- [ ] Add Application Gateway + WAF for internet-facing HTTP workloads
- [ ] Enable Private DNS Zones for Azure PaaS services
- [ ] Import enterprise CA certificate for TLS inspection in production
- [ ] Enable Azure Policy initiative to enforce Firewall use across the subscription

---

## References

- [Zero-trust network for web applications with Azure Firewall and Application Gateway](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)
- [Azure Firewall Premium features](https://learn.microsoft.com/en-us/azure/firewall/premium-features)
- [Zero Trust security principles](https://learn.microsoft.com/en-us/security/zero-trust/zero-trust-overview)
- [Azure network security overview](https://learn.microsoft.com/en-us/azure/security/fundamentals/network-overview)
- [CAF Naming Conventions](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming)
- [CAF Resource Abbreviations](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)

## Existing Terraform flow logs

Azure has retired creation of new NSG flow logs. Existing deployments that manage these logs must set `enable_legacy_nsg_flow_log = true` before upgrading to keep their current resources while planning migration. Review the plan and preserve your log storage account and retention policy before changing this setting. [Microsoft migration guide](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-migrate)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.17.3. The 5 mock plans run locally. The workload uses [avm-res-network-firewallpolicy 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-firewallpolicy/azurerm/0.4.0). Set `enable_avm_telemetry` to opt in to module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py security/zero-trust-network-firewall/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/azure-firewall 0.11.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/azure-firewall/0.11.1/avm/res/network/azure-firewall). For fresh deployments the firewall module names its nested IP configurations after their attached public IP resources. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. The module retains the original subnets, rule placement and public IPs.

## AVM compatibility

**Bicep.** For a new deployment the firewall uses the existing public IP resource names for its data and management IP configurations. Existing callers that address fw-ipconfig or fw-mgmt-ipconfig by child ID require a migration.

A TIC 3.0 pilot exports network-rule records to a dedicated event hub and reconciles two test flows with destination receipts. [Deploy and check the export](tic-export/README.md)
