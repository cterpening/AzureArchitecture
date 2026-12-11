mock_provider "azapi" {}
mock_provider "modtm" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
  mock_resource "azurerm_mssql_server" {
    defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Sql/servers/sql-test" }
  }
}

variables {
  resource_group_name     = "test"
  location                = "eastus"
  sql_server_name         = "sql-test"
  sql_admin_username      = "sqladmin"
  sql_admin_password      = "SyntheticOnly!1234"
  sql_aad_admin_login     = "db-admin@example.org"
  sql_aad_admin_object_id = "00000000-0000-0000-0000-000000000002"
}

run "pricing_requires_private_connectivity" {
  command = plan
  variables {
    refactor_oidc_issuer    = "https://eastus.oic.prod-aks.azure.com/tenant/cluster/"
    enable_private_endpoint = false
  }
  expect_failures = [azurerm_user_assigned_identity.pricing[0]]
}

run "private_defaults" {
  command = plan
  assert {
    condition     = length(azurerm_user_assigned_identity.pricing) == 0 && output.refactor_contract == null
    error_message = "The pricing workload requires explicit opt-in."
  }
  assert {
    condition     = length(azurerm_cosmosdb_sql_database.commerce) == 0 && length(azurerm_api_management_api.commerce) == 0
    error_message = "Existing SQL deployments must retain their resource set."
  }
  assert {
    condition = (
      !nonsensitive(module.sql_main.resource.public_network_access_enabled) && nonsensitive(module.sql_main.resource.minimum_tls_version) == "1.2" &&
      nonsensitive(module.sql_main.resource.azuread_administrator)[0].object_id == var.sql_aad_admin_object_id &&
      azurerm_mssql_database.main.transparent_data_encryption_enabled && azurerm_mssql_database.main.sku_name == "S0" &&
      one(azurerm_mssql_database.main.short_term_retention_policy).retention_days == 30 &&
      length(azurerm_mssql_database.main.long_term_retention_policy) == 0 &&
      length(azurerm_mssql_firewall_rule.azure_services) == 0 && length(azurerm_private_endpoint.sql) == 0 &&
      length(azurerm_mssql_server_extended_auditing_policy.main) == 0 && length(azurerm_mssql_server_security_alert_policy.main) == 1
    )
    error_message = "Use encrypted, private S0 defaults and create an audit policy only with a destination."
  }
}

run "production_private_connectivity_and_audit" {
  command = plan
  variables {
    refactor_oidc_issuer       = "https://eastus.oic.prod-aks.azure.com/tenant/cluster/"
    environment                = "prod"
    database_sku               = "P1"
    enable_zone_redundancy     = true
    private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/vnet/subnets/data"
    vnet_id                    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/vnet"
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
    audit_storage              = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/sqlaudit", blob_endpoint = "https://sqlaudit.blob.core.windows.net" }
  }
  assert {
    condition     = azurerm_federated_identity_credential.pricing[0].subject == "system:serviceaccount:refactor:pricing" && azurerm_federated_identity_credential.pricing[0].issuer == var.refactor_oidc_issuer
    error_message = "Restrict federation to the pricing service account and configured issuer."
  }
  assert {
    condition = (
      azurerm_mssql_database.main.zone_redundant && one(azurerm_mssql_database.main.long_term_retention_policy).yearly_retention == "P7Y" &&
      one(azurerm_private_endpoint.sql[0].private_service_connection).subresource_names[0] == "sqlServer" &&
      length(azurerm_private_endpoint.sql[0].private_dns_zone_group) == 1 && azurerm_private_dns_zone_virtual_network_link.sql[0].virtual_network_id == var.vnet_id &&
      azurerm_mssql_server_extended_auditing_policy.main[0].storage_endpoint == var.audit_storage.blob_endpoint &&
      azurerm_mssql_server_extended_auditing_policy.main[0].log_monitoring_enabled && azurerm_role_assignment.audit_storage[0].scope == var.audit_storage.id &&
      one(azurerm_monitor_diagnostic_setting.master_audit[0].enabled_log).category == "SQLSecurityAuditEvents" &&
      length(azurerm_monitor_diagnostic_setting.database[0].enabled_log) == 9
    )
    error_message = "Enable production retention, private DNS, audit storage access and database-level diagnostic settings."
  }
}

run "public_basic_and_security_opt_outs" {
  command = plan
  variables {
    database_sku            = "Basic"
    enable_private_endpoint = false
    enable_threat_detection = false
    enable_auditing         = false
    enable_diagnostics      = false
    backup_retention_days   = 35
  }
  assert {
    condition = (
      nonsensitive(module.sql_main.resource.public_network_access_enabled) && azurerm_mssql_firewall_rule.azure_services[0].start_ip_address == "0.0.0.0" &&
      one(azurerm_mssql_database.main.short_term_retention_policy).retention_days == 7 &&
      length(azurerm_mssql_server_security_alert_policy.main) == 0 && length(azurerm_monitor_diagnostic_setting.database) == 0
    )
    error_message = "Use the Basic seven-day limit and create only the explicitly selected public-mode firewall."
  }
}

run "polyglot_storage_and_gateway" {
  command = plan
  variables {
    polyglot = {
      cosmos_account       = "commerce-test"
      apim_service         = "apim-test"
      catalog_principal_id = "00000000-0000-0000-0000-000000000003"
      catalog_host         = "catalog.example.org"
      orders_host          = "orders.example.org"
      catalog_app_id       = "00000000-0000-0000-0000-000000000004"
      orders_app_id        = "00000000-0000-0000-0000-000000000005"
    }
  }
  assert {
    condition = (
      azurerm_cosmosdb_sql_container.products[0].partition_key_paths[0] == "/sku" &&
      endswith(azurerm_cosmosdb_sql_role_assignment.catalog[0].scope, "/dbs/commerce/colls/products") &&
      endswith(azurerm_cosmosdb_sql_role_assignment.catalog[0].role_definition_id, "/00000000-0000-0000-0000-000000000001") &&
      azurerm_cosmosdb_sql_role_assignment.catalog[0].principal_id == var.polyglot.catalog_principal_id &&
      azurerm_api_management_api.commerce["orders"].path == "shop/orders" &&
      azurerm_api_management_api.commerce["catalog"].service_url == "https://catalog.example.org" &&
      alltrue([for api in azurerm_api_management_api.commerce : api.subscription_required]) &&
      strcontains(azurerm_api_management_api_policy.commerce["orders"].xml_content, "api://${var.polyglot.orders_app_id}")
    )
    error_message = "Each authenticated route must reach its own service, with catalog read access restricted to its container."
  }
}
