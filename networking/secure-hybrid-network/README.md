# Secure Hybrid Network

Browse the [Terraform](terraform/) and [Bicep](bicep/) folders. Azure Verified Modules variants are available for [Terraform](AVM_Terraform/) and [Bicep](AVM_Bicep/).

## Overview

This solution implements a secure hybrid network architecture that connects an on-premises datacenter to Azure using a site-to-site VPN connection with a DMZ (demilitarized zone) for enhanced security. The architecture provides network segmentation, centralized security controls, and secure connectivity between on-premises and cloud resources.

**Source**: [Network DMZ between Azure and an on-premises datacenter](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz)

**Category**: Networking
**Status**: Implemented

## Existing gateway deployments

Fresh deployments use VpnGw1AZ with zone-redundant Standard static public IPs in a region supporting zones 1, 2 and 3. The AVM Bicep entry point uses `vNetGatewayConfig1` for the VPN IP configuration. The native Bicep entry point uses `vnetGatewayConfig`. Check any external references to those nested IDs before switching entry points.

For an existing gateway, use the Azure guided migration first and validate tunnel connectivity, routes and public IPs before committing the migration. Changing a SKU or public IP zones in place can propose replacement and disrupt connections. Reconcile or import the resulting resource IDs in Terraform state, then review `terraform -chdir=terraform plan` or the Bicep what-if before applying the example. [VPN SKU migration](https://learn.microsoft.com/en-us/azure/vpn-gateway/gateway-sku-consolidation).

## Architecture

This implementation creates:

- **Virtual Network** with multiple subnets for different security zones
- **VPN Gateway** for site-to-site connectivity to on-premises
- **DMZ Subnet** with network virtual appliances (NVAs) for traffic inspection
- **Azure Firewall** for centralized network security and traffic filtering
- **Network Security Groups (NSGs)** for subnet-level security
- **User-Defined Routes (UDRs)** for traffic routing through security appliances
- **Azure Bastion** for secure RDP/SSH access to VMs
- **Log Analytics** for network monitoring and diagnostics

## Key Features

- **Defense in Depth**: Multiple layers of security controls
- **Traffic Inspection**: All traffic flows through security appliances
- **Secure Connectivity**: Encrypted VPN tunnel to on-premises
- **Network Segmentation**: Separate subnets for different workload tiers
- **Centralized Management**: Azure Firewall for unified security policy
- **Monitoring**: Comprehensive logging and diagnostics

## Prerequisites

- Azure subscription with appropriate permissions
- Terraform >= 1.0 or Azure CLI with Bicep
- On-premises VPN device (for actual connectivity)
- Understanding of networking concepts (subnets, routing, VPN)

## Quick Start

### Terraform Deployment

```bash
# Navigate to the solution directory
cd networking/secure-hybrid-network

# Initialize Terraform
terraform -chdir=terraform init

# Review the planned changes
terraform -chdir=terraform plan

# Deploy the infrastructure
terraform -chdir=terraform apply

# View outputs
terraform -chdir=terraform output
```

### Bicep Deployment

```bash
# Navigate to the Bicep directory
cd networking/secure-hybrid-network/bicep

# Deploy using Azure CLI
az deployment sub create \
  --location eastus \
  --template-file main.bicep \
  --parameters parameters.example.json

# View outputs
az deployment sub show \
  --name main \
  --query properties.outputs
```

## Configuration

### Required Variables

Create a `terraform/terraform.tfvars` file based on `terraform/terraform.tfvars.example`:

```hcl
# Basic Configuration
location            = "eastus"
environment         = "prod"
project_name        = "secure-hybrid"

# Network Configuration
vnet_address_space  = ["10.0.0.0/16"]
gateway_subnet      = "10.0.0.0/27"
dmz_subnet          = "10.0.1.0/24"
internal_subnet     = "10.0.2.0/24"
management_subnet   = "10.0.3.0/24"

# VPN Configuration
on_premises_gateway_ip = "203.0.113.1"
on_premises_address_space = ["192.168.0.0/16"]
vpn_shared_key      = "your-secure-shared-key"

# Tags
tags = {
  Environment = "Production"
  ManagedBy   = "Terraform"
  CostCenter  = "IT"
}
```

### Optional Features

- **Azure Firewall Premium**: Enable for advanced threat protection
- **DDoS Protection**: Enable for enhanced DDoS mitigation
- **Network Watcher**: Enable for network diagnostics
- **Traffic Analytics**: Enable for traffic flow analysis

## Deployed Resources

### Networking
- Virtual Network with 4+ subnets
- VPN Gateway (VpnGw1AZ or higher SKU)
- Local Network Gateway (represents on-premises)
- VPN Connection (site-to-site)
- Azure Firewall (Standard or Premium)
- Azure Bastion for secure access

### Security
- Network Security Groups for each subnet
- User-Defined Routes for traffic steering
- Azure Firewall rules and policies
- DDoS Protection Plan (optional)

### Monitoring
- Log Analytics Workspace
- Network Watcher
- Diagnostic Settings for all network resources
- Traffic Analytics (optional)

## Network Flow

1. **Inbound from On-Premises**:
   - Traffic enters through VPN Gateway
   - Routes through DMZ subnet
   - Inspected by Azure Firewall
   - Forwarded to internal subnet

2. **Outbound to On-Premises**:
   - Traffic from internal subnet
   - Routes through Azure Firewall
   - Inspected in DMZ
   - Exits through VPN Gateway

3. **Internet Traffic**:
   - Outbound traffic routes through Azure Firewall
   - Firewall applies security rules
   - NAT gateway provides outbound connectivity

## Security Considerations

### Network Segmentation
- Separate subnets for different security zones
- DMZ for internet-facing resources
- Internal subnet for backend workloads
- Management subnet for administrative access

### Access Control
- NSGs restrict traffic between subnets
- Azure Firewall enforces application and network rules
- Bastion provides secure administrative access
- No public IPs on internal VMs

### Encryption
- VPN tunnel encrypts all traffic to on-premises
- TLS/SSL for application-level encryption
- Azure Disk Encryption for VM disks

### Monitoring
- All network traffic logged to Log Analytics
- Azure Firewall logs all allowed/denied traffic
- NSG flow logs capture subnet-level traffic
- Alerts configured for security events

## Cost Considerations

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $39.96 | $1,215.45 | $14,585.40 |
| Including example usage | $40.34 | $1,226.95 | $14,723.40 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->


### Primary Cost Drivers
- **VPN Gateway**: ~$140-$500/month depending on SKU
- **Azure Firewall**: ~$1.25/hour + data processing
- **Azure Bastion**: ~$140/month
- **Log Analytics**: Based on data ingestion
- **Bandwidth**: Outbound data transfer charges

### Cost Optimization
- Use VpnGw1AZ SKU for development/test
- Consider Azure Firewall Basic for smaller deployments
- Use Log Analytics data retention policies
- Monitor and optimize firewall rules

**Estimated Monthly Cost**: $500-$2,000 depending on configuration and traffic

## Operational Considerations

### VPN Gateway Management
- Monitor VPN connection health
- Configure BGP for dynamic routing (optional)
- Test failover scenarios
- Keep firmware updated on on-premises device

### Firewall Management
- Regularly review and update firewall rules
- Use Azure Firewall Manager for centralized management
- Implement threat intelligence feeds
- Monitor firewall metrics and logs

### Monitoring and Alerts
- Configure alerts for VPN disconnections
- Monitor firewall throughput and latency
- Track NSG flow logs for anomalies
- Use Network Watcher for troubleshooting

### Disaster Recovery
- Document VPN configuration
- Backup firewall rules and policies
- Test failover procedures
- Maintain runbooks for common issues

## Troubleshooting

### VPN Connection Issues
```bash
# Check VPN connection status
az network vpn-connection show \
  --name vpn-connection \
  --resource-group rg-secure-hybrid

# View VPN diagnostics
az network vpn-connection show-device-config-script \
  --name vpn-connection \
  --resource-group rg-secure-hybrid
```

### Firewall Issues
```bash
# Check firewall logs
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "AzureDiagnostics | where Category == 'AzureFirewallApplicationRule'"

# View firewall metrics
az monitor metrics list \
  --resource <firewall-id> \
  --metric "ApplicationRuleHit"
```

### Network Connectivity
```bash
# Test connectivity using Network Watcher
az network watcher test-connectivity \
  --source-resource <vm-id> \
  --dest-address <destination-ip> \
  --dest-port 443
```

## Examples

See the `examples/` directory for:
- Sample NSG rules
- Firewall rule configurations
- VPN device configuration templates
- Monitoring queries and dashboards

## Known Limitations

- VPN Gateway requires on-premises VPN device
- Azure Firewall has throughput limits based on SKU
- Cross-region traffic incurs additional costs
- Some features require Premium SKU

## Next Steps

1. **Configure On-Premises VPN Device**: Use the configuration script from Azure
2. **Implement Firewall Rules**: Define application and network rules
3. **Deploy Workloads**: Deploy VMs to internal subnet
4. **Configure Monitoring**: Set up alerts and dashboards
5. **Test Connectivity**: Verify end-to-end connectivity
6. **Document Procedures**: Create runbooks for operations

## Additional Resources

- [Azure VPN Gateway Documentation](https://learn.microsoft.com/en-us/azure/vpn-gateway/)
- [Azure Firewall Documentation](https://learn.microsoft.com/en-us/azure/firewall/)
- [Network Security Best Practices](https://learn.microsoft.com/en-us/azure/security/fundamentals/network-best-practices)
- [Hub-Spoke Network Topology](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/hybrid-networking/hub-spoke)

## Contributing

Contributions are welcome! Please ensure:
- Code follows Terraform/Bicep best practices
- Documentation is updated
- Security considerations are addressed
- Examples are tested and working

## License

This solution is provided as-is under the MIT License.

## Existing Terraform flow logs

Azure has retired creation of new NSG flow logs. Existing deployments that manage these logs must set `enable_nsg_flow_logs = true` before upgrading to keep their current resources while planning migration. Review the plan and preserve your log storage account and retention policy before changing this setting. [Microsoft migration guide](https://learn.microsoft.com/azure/network-watcher/nsg-flow-logs-migrate)

## Terraform with Azure Verified Modules

From [AVM_Terraform](AVM_Terraform/main.tf), run `terraform init -backend=false`, `terraform validate` and `terraform test` with Terraform 1.13.5. The 4 mock plans run locally. The workload uses [avm-res-network-firewallpolicy 0.4.0](https://registry.terraform.io/modules/Azure/avm-res-network-firewallpolicy/azurerm/0.4.0). After initialization, run `python scripts/avm_terraform_plans.py networking/secure-hybrid-network/AVM_Terraform` from the repository root to check properties inside the published module. The variant disables module usage telemetry.

Use a separate Terraform state for a new installation. To adopt existing resources, review their ARM IDs and import or move the state bindings before applying a plan.

## Bicep with Azure Verified Modules

From the repository root, run `python scripts/avm-bicep-batches/check.py networking/secure-hybrid-network/AVM_Bicep` with Bicep CLI 0.49.2 on PATH. The check builds [AVM_Bicep/main.bicep](AVM_Bicep/main.bicep) and compares the resource IDs, properties and outputs with the original for default and custom inputs. Supply `enableAvmTelemetry=true` to opt in to module usage telemetry. The workload uses [avm/res/network/virtual-network-gateway 0.14.0](https://github.com/Azure/bicep-registry-modules/tree/avm/res/network/virtual-network-gateway/0.14.0/avm/res/network/virtual-network-gateway). For fresh deployments, the gateway module names its nested IP configurations vNetGatewayConfig1 and vNetGatewayConfig2 in slot order. Retain the original entry point for in-place adoption or dependencies on prior IP configuration IDs. Public IPs, subnets and gateway SKUs are compared independently.
