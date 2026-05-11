# Hub-Spoke + Network Security Module Integration Guide

## Overview
Integrate Network Security Module (NSGs, firewall rules, flow logs) into Hub-Spoke topology.

## Integration Points

### 1. Hub VNet NSGs
Add to hub shared services subnet:
```hcl
resource "azurerm_network_security_group" "hub_shared_services" {
  name                = "${local.resource_prefix}-hub-shared-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowFromComputeSubnet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = local.compute_subnet_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 1000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}
```

### 2. Spoke Subnet NSGs
Add per-spoke application subnet:
```hcl
resource "azurerm_network_security_group" "spoke_app" {
  for_each = local.spokes
  
  name                = "${local.resource_prefix}-${each.key}-app-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowFromLoadBalancer"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80,443"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowFromHub"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = local.hub_address_space
    destination_address_prefix = "*"
  }
}
```

### 3. Flow Logs Configuration
```hcl
resource "azurerm_network_watcher_flow_log" "hub_flow_logs" {
  network_watcher_name       = azurerm_network_watcher.main.name
  resource_group_name        = azurerm_resource_group.main.name
  network_security_group_id  = azurerm_network_security_group.hub_shared_services.id
  storage_account_id         = azurerm_storage_account.flow_logs.id
  enabled                    = true
  version                    = 2
  retention_policy_enabled   = true
  retention_policy_days      = 30

  traffic_analytics {
    enabled               = true
    workspace_id          = azurerm_log_analytics_workspace.main.workspace_id
    workspace_region      = azurerm_log_analytics_workspace.main.location
    workspace_resource_id = azurerm_log_analytics_workspace.main.id
    interval_in_minutes   = 10
  }
}
```

## Deployment Steps

1. **Add NSG resources** to hub-spoke Terraform templates
2. **Associate NSGs** to subnets in VNet definition
3. **Enable flow logs** and configure Log Analytics workspace
4. **Deploy**: `terraform apply`
5. **Verify**: Check NSG rules in portal and flow logs in Log Analytics

## Testing

```bash
# Test spoke-to-hub connectivity (should succeed)
az network nic show-effective-route-table --ids <spoke-nic-id>

# Test hub-to-spoke (should fail without allow rule)
# Add temporary allow rule, test, remove

# Verify flow logs
az monitor log-analytics query -w <workspace-id> \
  --analytics-query 'AzureNetworkAnalytics_CL | take 10'
```

## Cost Impact
- NSG: Included
- Flow Logs: ~$0.50-1/month per NSG
- Log Analytics ingestion: ~$2-5/month
- **Total**: +$2.50-6/month

## Next Steps
1. Apply NSG rules
2. Monitor flow logs for 1 week
3. Tune rules based on observed traffic
4. Document baseline policies