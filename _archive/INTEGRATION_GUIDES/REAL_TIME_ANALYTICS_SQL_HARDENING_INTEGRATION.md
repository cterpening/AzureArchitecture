# Real-Time Analytics + SQL Hardening Integration Guide

## Overview
Add SQL Server auditing, threat detection, TDE, and private endpoints to Real-Time Analytics SQL Database.

## Integration Points

### 1. Transparent Data Encryption (TDE)
```hcl
resource "azurerm_mssql_database" "main" {
  # ... existing config ...
  
  # TDE is enabled by default, but explicitly configure
  transparent_data_encryption_enabled = true
}

# Optional: Use customer-managed keys from Key Vault
resource "azurerm_mssql_server_transparent_data_encryption" "main" {
  server_id        = azurerm_mssql_server.main.id
  key_vault_key_id = azurerm_key_vault_key.sql_tde.id
}
```

### 2. SQL Server Auditing
```hcl
resource "azurerm_mssql_server_auditing_policy" "main" {
  server_id              = azurerm_mssql_server.main.id
  storage_endpoint       = azurerm_storage_account.audit.primary_blob_endpoint
  storage_account_access_key = azurerm_storage_account.audit.primary_access_key
  storage_account_access_key_is_secondary = false
  retention_days         = 90
  audit_actions_and_groups = [
    "BATCH_COMPLETED_GROUP",
    "SUCCESSFUL_DATABASE_AUTHENTICATION_GROUP",
    "FAILED_DATABASE_AUTHENTICATION_GROUP"
  ]
}

# Send audit logs to Log Analytics
resource "azurerm_mssql_server_extended_auditing_policy" "main" {
  server_id              = azurerm_mssql_server.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  log_monitoring_enabled = true
  retention_in_days      = 90
}
```

### 3. Advanced Threat Protection
```hcl
resource "azurerm_mssql_server_security_alert_policy" "main" {
  resource_group_name        = azurerm_resource_group.main.name
  server_name                = azurerm_mssql_server.main.name
  state                      = "Enabled"
  disabled_alerts            = []
  email_addresses            = [var.admin_email]
  email_notifications_enabled = true
  retention_days             = 30
}

# Threat detection for database
resource "azurerm_mssql_database_threat_detection_policy" "main" {
  resource_group_name        = azurerm_resource_group.main.name
  server_name                = azurerm_mssql_server.main.name
  database_name              = azurerm_mssql_database.main.name
  state                      = "Enabled"
  disabled_alerts            = []
  email_addresses            = [var.admin_email]
  email_notifications_enabled = true
  retention_days             = 30
}
```

### 4. Private Endpoint
```hcl
resource "azurerm_private_endpoint" "sql" {
  name                = "${local.resource_prefix}-sql-pe"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints.id

  private_service_connection {
    name                           = "sql-psc"
    private_connection_resource_id = azurerm_mssql_server.main.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }
}

# Private DNS zone
resource "azurerm_private_dns_zone" "sql" {
  name                = "privatelink.database.windows.net"
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_private_dns_zone_virtual_network_link" "sql" {
  name                  = "sql-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.sql.name
  virtual_network_id    = azurerm_virtual_network.main.id
}
```

### 5. Network Rules
```lhcl
resource "azurerm_mssql_server_firewall_rule" "azure_services" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# Restrict to specific IP ranges
resource "azurerm_mssql_server_firewall_rule" "stream_analytics" {
  name             = "AllowStreamAnalytics"
  server_id        = azurerm_mssql_server.main.id
  start_ip_address = var.stream_analytics_ip
  end_ip_address   = var.stream_analytics_ip
}
```

## Deployment Steps

1. Enable TDE on SQL Database
2. Configure SQL Server auditing to storage account + Log Analytics
3. Enable Advanced Threat Protection with alerts
4. Deploy SQL Server threat detection policy
5. Create private endpoint for SQL Server
6. Create private DNS zone for privatelink.database.windows.net
7. Add specific firewall rules (remove overly permissive rules)
8. Test connectivity via private endpoint

## Testing

```bash
# Verify TDE is enabled
az sql db show -g $RG -s $SQL_SERVER -n $DB \
  --query 'transparentDataEncryptionEnabled'

# Test SQL audit logging
# Connect to database and check audit logs in Azure Portal

# Verify private endpoint DNS
nslookup <server>.database.windows.net
# Should resolve to private IP

# Test threat detection by enabling a threat
# Portal > SQL Server > Security > Threat Detection > Alert enabled
```

## Cost Impact
- TDE: Included
- Auditing: ~$2-5/month (storage + Log Analytics)
- Threat Detection: Included
- Private Endpoint: $0.70/month
- **Total**: +$3-6/month

## Next Steps
1. Enable auditing and threat detection
2. Configure alert recipients
3. Deploy private endpoint
4. Test threat detection alerts