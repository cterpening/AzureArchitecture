# Serverless API + Private Endpoints Integration Guide

## Overview
Add private endpoints to Functions, APIM, and Cosmos DB for complete network isolation in Serverless API.

## Integration Points

### 1. Function App Private Endpoint
```hcl
resource "azurerm_private_endpoint" "function_app" {
  name                = "${local.resource_prefix}-func-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "func-psc"
    private_connection_resource_id = azurerm_function_app.main.id
    subresource_names              = ["functionApp"]
    is_manual_connection           = false
  }
}
```

### 2. API Management Private Endpoint
```hcl
resource "azurerm_private_endpoint" "apim" {
  name                = "${local.resource_prefix}-apim-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "apim-psc"
    private_connection_resource_id = azurerm_api_management.main.id
    subresource_names              = ["gateway"]
    is_manual_connection           = false
  }
}
```

### 3. Cosmos DB Private Endpoint
```hcl
resource "azurerm_private_endpoint" "cosmos" {
  name                = "${local.resource_prefix}-cosmos-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "cosmos-psc"
    private_connection_resource_id = azurerm_cosmosdb_account.main.id
    subresource_names              = ["Sql"]
    is_manual_connection           = false
  }
}
```

### 4. Private DNS Zones
```hcl
# Private DNS zones for private endpoint resolution
resource "azurerm_private_dns_zone" "function_app" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_private_dns_zone" "cosmos" {
  name                = "privatelink.documents.azure.com"
  resource_group_name = azurerm_resource_group.main.name
}

# Link to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "function_app" {
  name                  = "func-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.function_app.name
  virtual_network_id    = azurerm_virtual_network.main.id
}
```

### 5. Network ACLs
```hcl
# Cosmos DB network rules
resource "azurerm_cosmosdb_account" "main" {
  # ... existing config ...
  
  is_virtual_network_filter_enabled = true
  virtual_network_rule {
    id = "${azurerm_subnet.functions.id}"
  }
  public_network_access_enabled = false
}

# Storage Account network rules
resource "azurerm_storage_account_network_rules" "main" {
  storage_account_id = azurerm_storage_account.main.id

  default_action             = "Deny"
  bypass                     = ["AzureServices"]
  virtual_network_subnet_ids = [azurerm_subnet.functions.id]
}
```

## Deployment Steps

1. Create private endpoint subnet in VNet
2. Create private DNS zones
3. Deploy private endpoints for Functions, APIM, Cosmos
4. Create DNS zone virtual network links
5. Update connection strings to use private DNS names
6. Disable public endpoints
7. Test connectivity via private endpoints

## Testing

```bash
# Verify private endpoint DNS resolution
nslookup <function-app-name>.azurewebsites.net
# Should resolve to private IP (10.x.x.x)

# Test Function invocation via private endpoint
key=$(az functionapp keys list -g $RG -n $FUNC_NAME --query 'functionKeys.default' -o tsv)
curl -X POST https://<function-app-name>.azurewebsites.net/api/function \
  -H "x-functions-key: $key"

# Verify public endpoint is disabled
az functionapp show -g $RG -n $FUNC_NAME \
  --query 'publicNetworkAccessEnabled'
```

## Cost Impact
- Private Endpoints (3): $0.70 each = $2.10/month
- Private DNS Zones (2): $0.50 each = $1.00/month
- **Total**: +$3.10/month

## Next Steps
1. Deploy private endpoints
2. Test private connectivity
3. Disable public endpoints
4. Monitor private DNS queries