# Hub-Spoke Topology - Bicep Deployment

This directory contains the Bicep implementation for deploying a reusable Azure hub-spoke network topology.


The template and example enable a **billable Azure Firewall and static public
IP**. For a new no-firewall lab, set `enableFirewall=false` before first
deployment. Do not toggle it in an existing environment without reviewing a
what-if and the egress impact. Firewall allow rules are not supplied, and the
gateway and Bastion subnets are reservations only. Bicep targets an existing
resource group and does not create Terraform's monitoring resources or managed
identity. See [the Terraform/Bicep comparison](../README.md#terraform-and-bicep-what-is-actually-provisioned).

From this directory, run `python tests/validate.py` with Python 3.9+ and the
Bicep CLI (tested with 0.49.2). The check compiles the template, verifies the
peering dependencies and conditional firewall resources, and round-trips the
default and no-firewall parameter sets. It does not sign in or simulate an Azure
deployment. The Azure CLI examples below are separate subscription-scoped steps.

## Prerequisites

- Azure CLI with Bicep support
- Azure subscription with permissions to create networking resources
- Planned non-overlapping CIDR ranges for hub and spoke virtual networks
- Understanding of Azure VNet peering, NSGs, and optional Azure Firewall routing

## Files

- `main.bicep` - Main Bicep template defining hub, spokes, peerings, firewall, and route tables
- `parameters.example.json` - Example parameter file to copy and customize

## Deployment Steps

### 1. Login to Azure

```bash
az login
```

### 2. Set Subscription

```bash
az account set --subscription <subscription-id>
```

### 3. Create Resource Group

```bash
az group create --name rg-hub-spoke-prod --location eastus
```

### 4. Prepare Parameters

Copy the example parameters file and customize it:

```bash
copy parameters.example.json parameters.json
```

Update:
- Hub and spoke address ranges to match your IP plan
- Firewall settings based on your security requirements
- Tags and naming standards
- Spoke definitions for your workloads or environments

### 5. Validate

```bash
az deployment group validate \
  --resource-group rg-hub-spoke-prod \
  --template-file main.bicep \
  --parameters parameters.json
```

### 6. Preview with What-If

```bash
az deployment group what-if \
  --resource-group rg-hub-spoke-prod \
  --template-file main.bicep \
  --parameters parameters.json
```

### 7. Deploy

```bash
az deployment group create \
  --resource-group rg-hub-spoke-prod \
  --template-file main.bicep \
  --parameters parameters.json \
  --name hub-spoke-topology-deployment
```

## Parameters

### Core Parameters

| Parameter | Description | Default |
|---|---|---|
| `hubVnetName` | Hub virtual network name | `vnet-hub-prod` |
| `location` | Azure region | Resource group location |
| `hubAddressSpace` | Hub VNet address space | `10.0.0.0/16` |

### Hub Subnet Parameters

| Parameter | Description | Default |
|---|---|---|
| `gatewaySubnetPrefix` | Gateway subnet prefix | `10.0.0.0/24` |
| `azureFirewallSubnetPrefix` | Azure Firewall subnet prefix | `10.0.1.0/24` |
| `azureBastionSubnetPrefix` | Azure Bastion subnet prefix | `10.0.2.0/24` |
| `sharedServicesSubnetPrefix` | Shared services subnet prefix | `10.0.10.0/24` |

### Security and Routing

| Parameter | Description | Default |
|---|---|---|
| `enableFirewall` | Deploy Azure Firewall | `true` |
| `firewallName` | Firewall resource name | `afw-hub-prod` |
| `firewallSkuTier` | Firewall SKU tier | `Standard` |
| `firewallZones` | Availability zones for firewall | `["1","2","3"]` |
| `enableGatewayTransit` | Advertise gateway transit from hub | `false` |
| `allowGatewayTransitToSpokes` | Allow spokes to use remote gateways | `false` |
| `enableResourceLock` | Apply CanNotDelete lock | `false` |

### Spoke Definition Structure

Each spoke object supports:

```json
{
  "name": "app1",
  "vnetName": "vnet-spoke-app1-prod",
  "addressSpace": "10.1.0.0/16",
  "subnetName": "workload",
  "subnetPrefix": "10.1.1.0/24",
  "tags": {
    "Workload": "App1"
  }
}
```

## Post-Deployment Checks

### Verify VNets

```bash
az network vnet list --resource-group rg-hub-spoke-prod --output table
```

### Verify Peerings

```bash
az network vnet peering list \
  --resource-group rg-hub-spoke-prod \
  --vnet-name vnet-hub-prod \
  --output table
```

### Verify Firewall

```bash
az network firewall show \
  --resource-group rg-hub-spoke-prod \
  --name afw-hub-prod
```

### Verify Routes

```bash
az network route-table list --resource-group rg-hub-spoke-prod --output table
```

## Updating the Deployment

```bash
az deployment group create \
  --resource-group rg-hub-spoke-prod \
  --template-file main.bicep \
  --parameters parameters.json \
  --name hub-spoke-topology-update
```

## Cleanup

```bash
az group delete --name rg-hub-spoke-prod --yes --no-wait
```

## Notes

- Ensure all hub and spoke address spaces are non-overlapping
- Gateway transit should only be enabled when hybrid connectivity is part of the design
- Azure Firewall adds cost and should be paired with explicit firewall rules in a real deployment
- Consider extending the hub with DNS forwarders, Private DNS Zones, Bastion, and gateway resources