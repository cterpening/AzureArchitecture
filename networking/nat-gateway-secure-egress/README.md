# Azure NAT Gateway Secure Egress

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

Deterministic, secure outbound internet connectivity for private workloads using **Azure NAT Gateway**. All egress traffic from private subnets flows through a static public IP address (or prefix), enabling allowlisting by external partners while ensuring no inbound internet traffic reaches the workload. Azure Bastion provides SSH/RDP access without exposing management ports to the internet.

When the optional [private Windows VM](WINDOWS_VM.md) is enabled, the monitored profile sends Bastion session events to the workspace’s resource-specific table. Terraform uses `enable_monitoring`; Bicep uses `enableWindowsAccessLogs`. Review access, retention and ingestion costs for session metadata. [Bastion audit log category](https://learn.microsoft.com/en-us/azure/azure-monitor/reference/supported-logs/microsoft-network-bastionhosts-logs)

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
│  AzureBastionSubnet  10.0.255.0/26      │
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
| `azurerm_nat_gateway` | Standard zonal NAT Gateway in zone 1 |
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
- Terraform 1.11.0 or later and AzureRM 5.16.0 for native Terraform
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
bastion_subnet_prefix  = "10.0.255.0/26"
public_ip_prefix_length = 31
```

```bash
cd networking/nat-gateway-secure-egress/terraform
terraform init
terraform plan
terraform apply
```

### Bicep

Run this example from the starter folder containing this README.

```bash
az group create --name rg-myworkload-prod --location eastus
az deployment group create \
  --resource-group rg-myworkload-prod \
  --template-file bicep/main.bicep \
  --parameters projectName=myworkload environment=prod
```

### Private Windows VM

Both templates support a single private Windows Server 2025 VM on the workload subnet. Enable it with `enable_windows_vm` (Terraform) or `enableWindowsVm` (Bicep). The default deploys the network alone. The [Windows VM runbook](WINDOWS_VM.md) covers credential inputs, Bastion access, managed disks, costs, adoption, cleanup and local tests. [Microsoft reference architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/n-tier/windows-vm)

## Customization

| Variable | Default | Description |
|---|---|---|
| `project_name` | *(required)* | Alphanumeric, max 12 chars |
| `environment` | `dev` | dev / staging / prod |
| `location` | `eastus2` | Azure region |
| `vnet_address_space` | `10.0.0.0/16` | VNet CIDR |
| `workload_subnet_prefix` | `10.0.1.0/24` | Workload subnet CIDR |
| `bastion_subnet_prefix` | `10.0.255.0/26` | Bastion subnet (/26 or larger for new deployments) |
| `public_ip_prefix_length` | `31` | /28–/31 prefix for egress IPs |
| `idle_timeout_minutes` | `10` | TCP idle timeout (4–120) |

## Operational Considerations

- **Deterministic egress IP**: External partners (SaaS APIs, on-premises firewalls) can allowlist both the standalone IP and the /31 prefix, since either can be selected for outbound connections.
- **SNAT port capacity**: NAT Gateway provides 64,512 SNAT ports per public IP. Add more IPs from the prefix pool if workloads need more concurrent connections.
- **Zone placement**: NAT Gateway is placed in zone 1 with zone-redundant PIPs. For full zone-redundant NAT, deploy one NAT Gateway per zone and associate each to a zone-specific subnet.
- **No inbound**: NAT Gateway is egress-only. Inbound traffic requires a separate Load Balancer or Application Gateway (no conflict with NAT GW).
- **Bastion SKU**: Basic Bastion is deployed. Upgrade to Standard for native client, file transfer, and shareable link features.

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $1.32 | $40.15 | $481.80 |
| Including example usage | $1.78 | $54.18 | $650.21 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


Bastion, NAT Gateway, processed data, public IP resources, log ingestion and storage have separate meters. The Windows option adds compute and managed disks. Model the selected region and usage in the [Azure pricing calculator](https://azure.microsoft.com/en-us/pricing/calculator/).

## Security Considerations

- NSG denies all internet inbound — workload VMs have no public IP and cannot be reached from internet.
- Bastion provides browser-based access over TLS. On the optional Windows NIC, only TCP 3389 from the Bastion subnet is allowed inbound.
- Existing Terraform NSG flow logs with Traffic Analytics can provide 10-minute egress telemetry.
- Combine with Azure Firewall for FQDN-level egress filtering (NAT GW handles SNAT, Firewall handles policy).

## Next Steps

1. Associate additional workload subnets to the NAT Gateway as workloads grow.
2. Integrate Azure Firewall in the same VNet and route `0.0.0.0/0` through the Firewall for FQDN-level egress control.
3. Configure Traffic Analytics alert rules in Log Analytics for abnormal egress patterns.
4. Add UDR (User Defined Route) to steer traffic through Azure Firewall before reaching NAT Gateway.

### Existing NSG flow logs

Terraform defaults legacy flow logging off. Azure has closed creation of new NSG flow logs and retires them on September 30, 2027. Use virtual network flow logs for new collection. Before upgrading an existing installation, set `enable_legacy_nsg_flow_log = true`, keep its original watcher and save the current state and lock file. Set `ARM_SUBSCRIPTION_ID`, run `terraform init -upgrade` and review a refreshed plan. The flow log's target must still be the workload NSG, with the same ARM ID, storage account, version 2, retention and Traffic Analytics settings. Creating a replacement NSG flow log would fail. [Microsoft flow-log migration guidance](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-migrate) · [AzureRM flow log schema](https://registry.terraform.io/providers/hashicorp/azurerm/5.16.0/docs/resources/network_watcher_flow_log)

The native Terraform configuration preserves the old provider's enabled private endpoint network policies on both subnets. It also keeps the storage account's 3.x permissions for public containers and cross-tenant replication. These settings allow those features at the account level. Compare them with your deployed settings and review any existing container access or replication rules during adoption. [AzureRM upgrade guidance](../../catalog/terraform-provider-review.md#upgrading-an-existing-installation)

## Terraform monitoring upgrade

An upgrade can plan removal of the former resource-level diagnostic setting. The monitoring workspace remains controlled by the starter configuration. [Resource scopes and migration details](../../scripts/diagnostic-setting-scopes.md)

## Terraform with Azure Verified Modules

After initialization, run the repository-level `python scripts/avm_terraform_plans.py networking/nat-gateway-secure-egress/AVM_Terraform` command to inspect properties inside the published module.

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 8 mock plans run locally. The workload uses [avm-res-network-natgateway 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-natgateway/azurerm/0.4.0). The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/nat-gateway-secure-egress/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/nat-gateway 2.1.1](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/nat-gateway/2.1.1/avm/res/network/nat-gateway).
