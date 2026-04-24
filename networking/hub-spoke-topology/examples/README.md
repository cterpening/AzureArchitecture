# Hub-Spoke Topology - Example Validation and Extension Guide

This directory contains example guidance for validating and extending the deployed hub-spoke topology.

## Example Scenarios

### 1. Add a Test VM to a Spoke
Deploy a simple VM or workload into a spoke subnet to verify:
- Hub-to-spoke connectivity
- Internet egress behavior
- NSG enforcement
- Route table propagation

### 2. Validate Peering
Use Azure CLI to inspect peering relationships:

```bash
az network vnet peering list \
  --resource-group rg-hub-spoke-prod \
  --vnet-name vnet-hub-prod \
  --output table
```

### 3. Validate Effective Routes
Check whether a spoke workload is routing through Azure Firewall:

```bash
az network nic show-effective-route-table --ids <network-interface-id>
```

Look for:
- `0.0.0.0/0` next hop `VirtualAppliance` when firewall is enabled
- VNet peering routes to the hub address space

### 4. Validate Firewall Placement
If Azure Firewall is enabled:

```bash
az network firewall show \
  --resource-group rg-hub-spoke-prod \
  --name afw-hub-prod \
  --query "ipConfigurations[].privateIPAddress"
```

### 5. Add Another Spoke
To extend the topology:
1. Add another spoke object to Terraform variables or Bicep parameters
2. Deploy changes
3. Verify VNet, subnet, peering, NSG, and route table creation

Example spoke object:

```json
{
  "name": "sharedapp",
  "vnetName": "vnet-spoke-sharedapp-prod",
  "addressSpace": "10.3.0.0/16",
  "subnetName": "workload",
  "subnetPrefix": "10.3.1.0/24",
  "tags": {
    "Workload": "SharedApp",
    "Tier": "Application"
  }
}
```

## Suggested Next Extensions

- Add Azure Firewall Policy and rule collections
- Add VPN Gateway or ExpressRoute Gateway in the hub
- Add Azure Bastion in the reserved bastion subnet
- Add Private DNS Zones linked to hub and spokes
- Add private endpoints for PaaS services in spoke VNets
- Add NSG rules tailored to specific workload ports and protocols

## Operational Checks

### Check Route Tables

```bash
az network route-table list \
  --resource-group rg-hub-spoke-prod \
  --output table
```

### Check NSGs

```bash
az network nsg list \
  --resource-group rg-hub-spoke-prod \
  --output table
```

### Check Subnets

```bash
az network vnet subnet list \
  --resource-group rg-hub-spoke-prod \
  --vnet-name vnet-hub-prod \
  --output table
```

## Cleanup Reminder

When testing is complete, delete temporary test workloads before deleting the full topology.