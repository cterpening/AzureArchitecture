# Azure NAT Gateway Secure Egress

## Overview

Deterministic, secure outbound internet connectivity for private workloads using **Azure NAT Gateway**. All egress traffic from private subnets flows through a static public IP address (or prefix), enabling allowlisting by external partners while ensuring no inbound internet traffic reaches the workload. Azure Bastion provides SSH/RDP access without exposing management ports to the internet.

## Source Reference

- [Azure NAT Gateway overview](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-overview)
- [Design secure egress with NAT Gateway](https://learn.microsoft.com/en-us/azure/nat-gateway/nat-gateway-design)
- [Azure NAT Gateway + Azure Firewall](https://learn.microsoft.com/en-us/azure/firewall/integrate-with-nat-gateway)

## Category

`networking`

## Status

✅ Implemented

## Architecture Overview

```
Internet
    │  ← inbound blocked (NSG DenyInternetInbound)
    │
    ▼  ← outbound only (all workload egress)
┌─────────────────────────────────────────┐
│  NAT Gateway (zone 1)                   │
│  Public IP: x.x.x.x (static)           │
│  Public IP Prefix: x.x.x.x/31          │
└───────────────────┬─────────────────────┘
                    │ routes all egress
┌───────────────────▼─────────────────────┐
│  Virtual Network  10.0.0.0/16           │
│                                         │
│  snet-workload  10.0.1.0/24  ──────────►│ NAT Gateway associated
│  (NSG: deny internet inbound)           │
│                                         │
│  AzureBastionSubnet  10.0.255.0/27      │
│  ← Bastion PIP (Standard)               │
└─────────────────────────────────────────┘
             │ RDP/SSH over TLS (no port 22/3389 exposed)
             ▼
        Azure Bastion
        (management access only)
```

## Deployed Resources

| Resource | Purpose |
|---|---|
| `azurerm_resource_group` | Container for all resources |
| `azurerm_log_analytics_workspace` | Flow log analytics (Traffic Analytics) |
| `azurerm_public_ip_prefix` | Static /31 IP prefix for deterministic egress range |
| `azurerm_public_ip` (NAT) | Static public IP for NAT Gateway |
| `azurerm_nat_gateway` | Zone-redundant NAT Gateway |
| `azurerm_nat_gateway_public_ip_association` | Binds static IP to NAT GW |
| `azurerm_nat_gateway_public_ip_prefix_association` | Binds prefix to NAT GW |
| `azurerm_virtual_network` | Hub VNet with workload + Bastion subnets |
| `azurerm_subnet` (workload) | Private workload subnet with NAT GW and NSG |
| `azurerm_subnet` (AzureBastionSubnet) | Required Bastion subnet |
| `azurerm_network_security_group` | Deny internet inbound, allow VNet inbound |
| `azurerm_public_ip` (Bastion) | Bastion host public IP |
| `azurerm_bastion_host` | Secure management access (no VM public IPs needed) |
| `azurerm_network_watcher` | NSG flow log collector |
| `azurerm_storage_account` | Flow log blob storage |
| `azurerm_network_watcher_flow_log` | Traffic Analytics with 10-min intervals |

## Prerequisites

- Azure subscription with Contributor access
- Terraform ≥ 1.0
- Azure CLI with Bicep extension
- `Microsoft.Network` RP registered

## Usage

### Terraform

```hcl
# terraform.tfvars
project_name           = "myworkload"
environment            = "prod"
location               = "eastus"
vnet_address_space     = "10.0.0.0/16"
workload_subnet_prefix = "10.0.1.0/24"
bastion_subnet_prefix  = "10.0.255.0/27"
public_ip_prefix_length = 31
```

```bash
cd networking/nat-gateway-secure-egress
terraform init
terraform plan -var-file=terraform.tfvars.example
terraform apply -var-file=terraform.tfvars.example
```

### Bicep

```bash
az group create --name rg-myworkload-prod --location eastus
az deployment group create \
  --resource-group rg-myworkload-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myworkload environment=prod
```

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `location` | `eastus` | Azure region |
| `vnet_address_space` | `10.0.0.0/16` | VNet CIDR |
| `workload_subnet_prefix` | `10.0.1.0/24` | Workload subnet CIDR |
| `bastion_subnet_prefix` | `10.0.255.0/27` | Bastion subnet (min /27) |
| `public_ip_prefix_length` | `31` | /28–/31 prefix for egress IPs |
| `idle_timeout_minutes` | `10` | TCP idle timeout (4–120) |

## Operational Considerations

- **Deterministic egress IP**: External partners (SaaS APIs, on-premises firewalls) can allowlist the single IP or the /31 prefix — no SNAT port exhaustion surprises.
- **SNAT port capacity**: NAT Gateway provides 64,512 SNAT ports per public IP. Add more IPs from the prefix pool if workloads need more concurrent connections.
- **Zone placement**: NAT Gateway is placed in zone 1 with zone-redundant PIPs. For full zone-redundant NAT, deploy one NAT Gateway per zone and associate each to a zone-specific subnet.
- **No inbound**: NAT Gateway is egress-only. Inbound traffic requires a separate Load Balancer or Application Gateway (no conflict with NAT GW).
- **Bastion SKU**: Basic Bastion is deployed. Upgrade to Standard for native client, file transfer, and shareable link features.

## Cost Considerations

- NAT Gateway: ~$0.045/hour + $0.045/GB processed egress.
- Public IP Prefix (/31): ~$0.006/hour for 2 IPs.
- Bastion Basic: ~$0.19/hour.
- Flow log storage: minimal (Standard LRS).
- **Cost saving vs VM public IPs**: Eliminating per-VM public IPs (Standard ~$0.005/hour each) and using NAT GW simplifies egress and typically reduces cost at scale.

## Security Considerations

- NSG denies all internet inbound — workload VMs have no public IP and cannot be reached from internet.
- Bastion provides browser-based RDP/SSH over TLS — port 22/3389 never open on NSG.
- Traffic Analytics with 10-minute intervals provides egress visibility and anomaly detection.
- Combine with Azure Firewall for FQDN-level egress filtering (NAT GW handles SNAT, Firewall handles policy).

## Next Steps

1. Associate additional workload subnets to the NAT Gateway as workloads grow.
2. Integrate Azure Firewall in the same VNet and route `0.0.0.0/0` through the Firewall for FQDN-level egress control.
3. Configure Traffic Analytics alert rules in Log Analytics for abnormal egress patterns.
4. Add UDR (User Defined Route) to steer traffic through Azure Firewall before reaching NAT Gateway.

### Existing NSG flow logs

Azure stopped accepting new NSG flow logs in June 2025. Terraform defaults legacy flow logging off. Before upgrading an existing installation, set `enable_legacy_nsg_flow_log = true` to retain its flow log and inspect the plan. The storage account remains available for existing records. Plan a migration before the September 2027 retirement. [Microsoft flow-log migration guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-migrate)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)
