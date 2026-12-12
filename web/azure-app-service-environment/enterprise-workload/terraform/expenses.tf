variable "expense_sql_admin" {
  description = "Enable the private expenses workload with this Microsoft Entra SQL administrator group."
  type        = object({ login = string, object_id = string })
  default     = null
  validation {
    condition     = var.expense_sql_admin == null ? true : (length(trimspace(var.expense_sql_admin.login)) > 0 && can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.expense_sql_admin.object_id)))
    error_message = "Supply a named Entra SQL administrator group and its object ID."
  }
}
locals {
  expenses_enabled       = var.expense_sql_admin != null
  expense_roles          = local.expenses_enabled ? toset(["web", "directory"]) : toset([])
  expense_public_origins = { for role, app in azurerm_linux_web_app.expense : role => app.default_hostname if role == "web" }
  agents_cidr            = "10.68.4.0/27"
}
resource "azurerm_subnet" "expense_agents" {
  count                           = local.expenses_enabled ? 1 : 0
  name                            = "expense-agents"
  resource_group_name             = azurerm_resource_group.main.name
  virtual_network_name            = azurerm_virtual_network.main.name
  address_prefixes                = [local.agents_cidr]
  default_outbound_access_enabled = false
}
resource "azurerm_public_ip" "expense_egress" {
  count               = local.expenses_enabled ? 1 : 0
  name                = "pip-expense-agents-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway" "expense_agents" {
  count               = local.expenses_enabled ? 1 : 0
  name                = "nat-expense-agents-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  sku_name            = "Standard"
  tags                = local.tags
}
resource "azurerm_nat_gateway_public_ip_association" "expense_agents" {
  count                = local.expenses_enabled ? 1 : 0
  nat_gateway_id       = azurerm_nat_gateway.expense_agents[0].id
  public_ip_address_id = azurerm_public_ip.expense_egress[0].id
}
resource "azurerm_subnet_nat_gateway_association" "expense_agents" {
  count          = local.expenses_enabled ? 1 : 0
  subnet_id      = azurerm_subnet.expense_agents[0].id
  nat_gateway_id = azurerm_nat_gateway.expense_agents[0].id
}
resource "azurerm_mssql_server" "expenses" {
  count                         = local.expenses_enabled ? 1 : 0
  name                          = "expenses-${var.name}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = var.location
  version                       = "12.0"
  public_network_access_enabled = false
  minimum_tls_version           = "1.2"
  azuread_administrator {
    login_username              = var.expense_sql_admin.login
    object_id                   = var.expense_sql_admin.object_id
    tenant_id                   = data.azurerm_client_config.active.tenant_id
    azuread_authentication_only = true
  }
  tags = local.tags
}
resource "azurerm_mssql_database" "expenses" {
  count     = local.expenses_enabled ? 1 : 0
  name      = "expenses"
  server_id = azurerm_mssql_server.expenses[0].id
  sku_name  = "Basic"
  tags      = local.tags
}
resource "azurerm_private_dns_zone" "expense_sql" {
  count               = local.expenses_enabled ? 1 : 0
  name                = "privatelink.database.windows.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}
resource "azurerm_private_dns_zone_virtual_network_link" "expense_sql" {
  count = local.expenses_enabled ? 1 : 0
  name  = "workload"

  private_dns_zone_id = azurerm_private_dns_zone.expense_sql[0].id
  virtual_network_id  = azurerm_virtual_network.main.id
  tags                = local.tags
}
resource "azurerm_private_endpoint" "expense_sql" {
  count               = local.expenses_enabled ? 1 : 0
  name                = "pe-expenses-${var.name}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.main["endpoints"].id
  private_service_connection {
    name                           = "sql"
    private_connection_resource_id = azurerm_mssql_server.expenses[0].id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }
  private_dns_zone_group {
    name                 = "sql"
    private_dns_zone_ids = [azurerm_private_dns_zone.expense_sql[0].id]
  }
  tags = local.tags
}
resource "azurerm_monitor_diagnostic_setting" "expense_sql" {
  count                      = local.expenses_enabled ? 1 : 0
  name                       = "expenses"
  target_resource_id         = azurerm_mssql_database.expenses[0].id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  enabled_log { category = "Errors" }
  enabled_log { category = "Timeouts" }
}
resource "azurerm_user_assigned_identity" "expense" {
  for_each            = local.expense_roles
  name                = "id-expenses-${each.key}-${var.name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}
resource "azurerm_linux_web_app" "expense" {
  for_each                                       = local.expense_roles
  name                                           = "expenses-${each.key}-${var.name}"
  resource_group_name                            = azurerm_resource_group.main.name
  location                                       = var.location
  service_plan_id                                = azurerm_service_plan.main.id
  https_only                                     = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.expense[each.key].id]
  }
  site_config {
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    app_command_line    = "node server.cjs"
    application_stack { node_version = "24-lts" }
    ip_restriction_default_action = "Deny"
    ip_restriction {
      name       = "upstream"
      priority   = 100
      action     = "Allow"
      ip_address = each.key == "web" ? local.networks.gateway : one(azurerm_subnet.ase.address_prefixes)
    }
    scm_use_main_ip_restriction       = false
    scm_ip_restriction_default_action = "Deny"
    scm_ip_restriction {
      name       = "private-deployment-agents"
      priority   = 100
      action     = "Allow"
      ip_address = local.agents_cidr
    }
  }
  app_settings = merge({
    APP_ROLE                 = each.key
    SQL_SERVER               = azurerm_mssql_server.expenses[0].fully_qualified_domain_name
    SQL_DATABASE             = azurerm_mssql_database.expenses[0].name
    IDENTITY_CLIENT_ID       = azurerm_user_assigned_identity.expense[each.key].client_id
    WEBSITE_RUN_FROM_PACKAGE = "1"
    }, each.key == "web" ? {
    DIRECTORY_URL = "https://expenses-directory-${var.name}.${azurerm_private_dns_zone.ase.name}"
    API_RESOURCE  = "api://${var.app_registrations.api}"
  } : {})
  auth_settings_v2 {
    auth_enabled           = true
    require_authentication = true
    require_https          = true
    unauthenticated_action = "Return401"
    excluded_paths         = each.key == "web" ? ["/health"] : []
    active_directory_v2 {
      client_id            = each.key == "web" ? var.app_registrations.web : var.app_registrations.api
      tenant_auth_endpoint = "https://login.microsoftonline.com/${data.azurerm_client_config.active.tenant_id}/v2.0"
      allowed_audiences    = each.key == "web" ? ["api://${var.app_registrations.web}", var.app_registrations.web] : ["api://${var.app_registrations.api}", var.app_registrations.api]
      allowed_applications = each.key == "directory" ? [azurerm_user_assigned_identity.expense["web"].client_id] : []
    }
    login { token_store_enabled = false }
  }
  tags = local.tags
}
output "expense_principals" { value = { for role, identity in azurerm_user_assigned_identity.expense : role => identity.principal_id } }
