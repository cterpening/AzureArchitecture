# Event-Driven Architecture + Network Isolation Integration Guide

## Overview
Add private endpoints and network ACLs to Event Grid, Service Bus, Storage for complete network isolation.

## Integration Points

### 1. Private Endpoints
```hcl
# Event Grid Private Endpoint
resource "azurerm_private_endpoint" "event_grid" {
  name                = "${local.resource_prefix}-eg-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "eg-psc"
    private_connection_resource_id = azurerm_eventgrid_topic.main.id
    subresource_names              = ["topic"]
    is_manual_connection           = false
  }
}

# Service Bus Private Endpoint
resource "azurerm_private_endpoint" "service_bus" {
  name                = "${local.resource_prefix}-sb-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "sb-psc"
    private_connection_resource_id = azurerm_servicebus_namespace.main.id
    subresource_names              = ["namespace"]
    is_manual_connection           = false
  }
}

# Storage Private Endpoint
resource "azurerm_private_endpoint" "storage" {
  name                = "${local.resource_prefix}-st-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "st-psc"
    private_connection_resource_id = azurerm_storage_account.main.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }
}
```

### 2. Network ACLs
```hcl
# Event Grid Network Rules
resource "azurerm_eventgrid_topic_network_rules" "main" {
  event_grid_topic_id = azurerm_eventgrid_topic.main.id

  ip_rule {
    ip_mask = azurerm_public_ip.app_gateway.ip_address
  }

  public_network_access_enabled = false
}

# Service Bus Network Rules
resource "azurerm_servicebus_namespace_network_rule_set" "main" {
  namespace_id = azurerm_servicebus_namespace.main.id

  default_action                = "Deny"
  trusted_services_access_enabled = true

  virtual_network_rule {
    subnet_id = azurerm_subnet.functions.id
  }
}

# Storage Account Network Rules
resource "azurerm_storage_account_network_rules" "main" {
  storage_account_id = azurerm_storage_account.main.id

  default_action             = "Deny"
  bypass                     = ["AzureServices"]
  virtual_network_subnet_ids = [azurerm_subnet.functions.id]
}
```

### 3. Diagnostics with Private Endpoints
```bash
# After deploying private endpoints, update Functions
# to use private connection strings from Key Vault

az keyvault secret set \
  --vault-name $KV_NAME \
  --name "EventGridEndpoint" \
  --value "https://<private-ip>/api/events"
```

## Deployment Steps

1. Create subnet for private endpoints
2. Deploy private endpoints for Event Grid, Service Bus, Storage
3. Configure network ACLs (default Deny, allow Azure services)
4. Update connection strings in Key Vault
5. Verify Functions can connect via private endpoints

## Testing

```bash
# Verify private endpoint DNS resolution
nslookup <service>.privatelink.<region>.eventgrid.azure.net

# Test connectivity from Functions subnet
az functionapp config connection-string list \
  --name $FUNCTION_APP_NAME \
  --resource-group $RG_NAME

# Verify public endpoint is disabled
az eventgrid topic show -n $TOPIC_NAME -g $RG_NAME \
  --query publicNetworkAccessEnabled
```

## Cost Impact
- Private Endpoints: $0.70 each = $2.10/month (3 endpoints)
- Network ACLs: Included
- **Total**: +$2.10/month

## Next Steps
1. Deploy private endpoints
2. Test private connectivity
3. Disable public endpoints
4. Monitor private DNS resolution