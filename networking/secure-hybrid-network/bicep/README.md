# Secure Hybrid Network - Bicep Implementation

This directory contains the Bicep implementation for the Secure Hybrid Network architecture.

## Overview

The Bicep template deploys a complete secure hybrid network infrastructure including:
- Virtual Network with multiple security zones
- VPN Gateway for site-to-site connectivity
- Azure Firewall for centralized security
- Azure Bastion for secure administrative access
- Network Security Groups and Route Tables
- Comprehensive monitoring and diagnostics

## Prerequisites

- Azure CLI 2.20.0 or later
- Bicep CLI (installed automatically with Azure CLI)
- Azure subscription with appropriate permissions
- On-premises VPN device configuration details

## Deployment

### 1. Prepare Parameters

Copy the example parameters file and update with your values:

```bash
cp parameters.example.json parameters.json
```

**Important**: Update the following required parameters:
- `onPremisesGatewayIp`: Public IP of your on-premises VPN device
- `vpnSharedKey`: Secure shared key for VPN connection (keep this secret!)
- `onPremisesAddressSpace`: Address ranges of your on-premises network

### 2. Validate Template

```bash
az bicep build --file main.bicep
```

### 3. Deploy to Azure

Deploy at subscription scope:

```bash
az deployment sub create \
  --name secure-hybrid-network \
  --location eastus \
  --template-file main.bicep \
  --parameters parameters.json
```

Or deploy with inline parameters:

```bash
az deployment sub create \
  --name secure-hybrid-network \
  --location eastus \
  --template-file main.bicep \
  --parameters \
    projectName=myproject \
    environment=prod \
    onPremisesGatewayIp=203.0.113.1 \
    vpnSharedKey=YourSecureSharedKey123!
```

### 4. Monitor Deployment

```bash
# Check deployment status
az deployment sub show \
  --name secure-hybrid-network \
  --query properties.provisioningState

# View deployment outputs
az deployment sub show \
  --name secure-hybrid-network \
  --query properties.outputs
```

## Parameters

### Required Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `onPremisesGatewayIp` | string | Public IP address of on-premises VPN device |
| `vpnSharedKey` | securestring | Shared key for VPN connection |

### Common Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `location` | string | eastus | Azure region |
| `environment` | string | prod | Environment (dev/staging/prod) |
| `projectName` | string | secure-hybrid | Project name for resource naming |
| `vnetAddressSpace` | array | ["10.0.0.0/16"] | Virtual network address space |
| `vpnGatewaySku` | string | VpnGw1 | VPN Gateway SKU |
| `firewallSkuTier` | string | Standard | Azure Firewall SKU |
| `enableBastion` | bool | true | Deploy Azure Bastion |

### Network Configuration

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `gatewaySubnetPrefix` | string | 10.0.0.0/27 | Gateway subnet CIDR |
| `firewallSubnetPrefix` | string | 10.0.255.0/26 | Firewall subnet CIDR |
| `dmzSubnetPrefix` | string | 10.0.1.0/24 | DMZ subnet CIDR |
| `internalSubnetPrefix` | string | 10.0.2.0/24 | Internal subnet CIDR |
| `bastionSubnetPrefix` | string | 10.0.3.0/27 | Bastion subnet CIDR |

### Advanced Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `enableActiveActiveVpn` | bool | false | Active-active VPN configuration |
| `enableBgp` | bool | false | Enable BGP routing |
| `enableDdosProtection` | bool | false | Enable DDoS Protection Standard |
| `firewallThreatIntelMode` | string | Alert | Threat intelligence mode |
| `logAnalyticsRetentionDays` | int | 30 | Log retention period |

## Outputs

The deployment provides the following outputs:

| Output | Description |
|--------|-------------|
| `resourceGroupName` | Name of the created resource group |
| `vnetId` | Virtual network resource ID |
| `vnetName` | Virtual network name |
| `vpnGatewayId` | VPN Gateway resource ID |
| `vpnGatewayPublicIp` | VPN Gateway public IP address |
| `firewallId` | Azure Firewall resource ID |
| `firewallPrivateIp` | Azure Firewall private IP address |
| `bastionId` | Azure Bastion resource ID |
| `logAnalyticsWorkspaceId` | Log Analytics workspace ID |
| `dmzSubnetId` | DMZ subnet resource ID |
| `internalSubnetId` | Internal subnet resource ID |

## Post-Deployment Steps

### 1. Configure On-Premises VPN Device

Get the VPN configuration script:

```bash
# Get resource group name from outputs
RG_NAME=$(az deployment sub show --name secure-hybrid-network --query properties.outputs.resourceGroupName.value -o tsv)

# Download VPN device configuration
az network vpn-connection show-device-config-script \
  --name vpncon-secure-hybrid-prod \
  --resource-group $RG_NAME \
  --vendor "Your-VPN-Vendor" \
  --device-family "Your-Device-Family" \
  --firmware-version "Your-Firmware-Version"
```

### 2. Configure Firewall Rules

Add application and network rules to Azure Firewall:

```bash
# Example: Allow HTTPS outbound
az network firewall application-rule create \
  --collection-name AllowHTTPS \
  --firewall-name afw-secure-hybrid-prod \
  --name AllowHTTPS \
  --protocols Https=443 \
  --resource-group $RG_NAME \
  --target-fqdns "*.microsoft.com" "*.azure.com" \
  --source-addresses "10.0.2.0/24" \
  --priority 100 \
  --action Allow
```

### 3. Test VPN Connectivity

```bash
# Check VPN connection status
az network vpn-connection show \
  --name vpncon-secure-hybrid-prod \
  --resource-group $RG_NAME \
  --query connectionStatus
```

### 4. Deploy Workloads

Deploy VMs or other resources to the internal subnet and verify connectivity through the secure network architecture.

## Architecture Notes

### Modular Design

The main Bicep template references several modules (not included in this simplified version):
- `log-analytics.bicep`: Log Analytics workspace
- `virtual-network.bicep`: VNet and subnets
- `network-security-group.bicep`: NSG rules
- `vpn-gateway.bicep`: VPN Gateway configuration
- `local-network-gateway.bicep`: On-premises gateway
- `vpn-connection.bicep`: Site-to-site connection
- `azure-firewall.bicep`: Firewall and policies
- `azure-bastion.bicep`: Bastion host
- `route-table.bicep`: User-defined routes

For a production deployment, you would create these module files or use a monolithic template.

### Security Considerations

- VPN shared key is marked as `@secure()` and won't appear in logs
- All traffic flows through Azure Firewall for inspection
- NSGs provide defense-in-depth at subnet level
- Bastion eliminates need for public IPs on VMs
- Comprehensive logging to Log Analytics

### Cost Optimization

- Start with VpnGw1 SKU for development
- Use Firewall Standard tier unless Premium features needed
- Consider Bastion Basic SKU for smaller deployments
- Set appropriate log retention periods

## Troubleshooting

### Deployment Failures

```bash
# View deployment errors
az deployment sub show \
  --name secure-hybrid-network \
  --query properties.error

# Check activity log
az monitor activity-log list \
  --resource-group $RG_NAME \
  --max-events 50
```

### VPN Connection Issues

```bash
# Reset VPN connection
az network vpn-connection reset \
  --name vpncon-secure-hybrid-prod \
  --resource-group $RG_NAME

# View VPN diagnostics
az network vpn-connection show \
  --name vpncon-secure-hybrid-prod \
  --resource-group $RG_NAME
```

## Cleanup

To remove all deployed resources:

```bash
# Get resource group name
RG_NAME=$(az deployment sub show --name secure-hybrid-network --query properties.outputs.resourceGroupName.value -o tsv)

# Delete resource group (this will delete all resources)
az group delete --name $RG_NAME --yes --no-wait
```

## Additional Resources

- [Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure VPN Gateway](https://learn.microsoft.com/en-us/azure/vpn-gateway/)
- [Azure Firewall](https://learn.microsoft.com/en-us/azure/firewall/)
- [Network DMZ Reference Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/dmz/secure-vnet-dmz)

## Support

For issues or questions:
1. Check the main README.md in the parent directory
2. Review Azure documentation
3. Check deployment logs and diagnostics
4. Consult with your network team for on-premises configuration