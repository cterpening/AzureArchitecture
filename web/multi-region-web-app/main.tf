terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy = true
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  regions = {
    primary = {
      location = var.primary_location
      priority = 1
    }
    secondary = {
      location = var.secondary_location
      priority = 2
    }
  }
}

resource "azurerm_resource_group" "main" {
  name     = "${var.resource_prefix}-rg"
  location = var.primary_location
  tags     = var.tags
}

resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.resource_prefix}-law-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = var.tags
}

resource "azurerm_traffic_manager_profile" "main" {
  name                   = var.traffic_manager_profile_name
  resource_group_name    = azurerm_resource_group.main.name
  traffic_routing_method = "Priority"

  dns_config {
    relative_name = var.traffic_manager_dns_name
    ttl           = var.traffic_manager_ttl
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = var.health_check_path
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }

  tags = var.tags
}

resource "random_password" "sql_admin" {
  for_each = local.regions
  length   = 24
  special  = true
}

resource "azurerm_application_insights" "regional" {
  for_each            = local.regions
  name                = "${var.resource_prefix}-${each.key}-ai-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = merge(var.tags, { RegionRole = each.key })
}

resource "azurerm_key_vault" "regional" {
  for_each                   = local.regions
  name                       = substr(replace("${var.resource_prefix}${each.key}kv${random_string.suffix.result}", "-", ""), 0, 24)
  location                   = each.value.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  tags                       = merge(var.tags, { RegionRole = each.key })

  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id

    secret_permissions = ["Get", "List", "Set", "Delete", "Purge"]
  }
}

resource "azurerm_mssql_server" "regional" {
  for_each                     = local.regions
  name                         = substr(replace("${var.resource_prefix}-${each.key}-sql-${random_string.suffix.result}", "-", ""), 0, 63)
  resource_group_name          = azurerm_resource_group.main.name
  location                     = each.value.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_username
  administrator_login_password = random_password.sql_admin[each.key].result
  minimum_tls_version          = "1.2"
  tags                         = merge(var.tags, { RegionRole = each.key })

  azuread_administrator {
    login_username = var.sql_aad_admin_login
    object_id      = var.sql_aad_admin_object_id
  }
}

resource "azurerm_mssql_database" "regional" {
  for_each       = local.regions
  name           = var.database_name
  server_id      = azurerm_mssql_server.regional[each.key].id
  collation      = "SQL_Latin1_General_CP1_CI_AS"
  max_size_gb    = var.database_max_size_gb
  sku_name       = var.database_sku
  zone_redundant = var.database_zone_redundant
  tags           = merge(var.tags, { RegionRole = each.key })
}

resource "azurerm_mssql_firewall_rule" "allow_azure_services" {
  for_each         = local.regions
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.regional[each.key].id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_key_vault_secret" "sql_connection_string" {
  for_each     = local.regions
  name         = "SqlConnectionString"
  value        = "Server=tcp:${azurerm_mssql_server.regional[each.key].fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.regional[each.key].name};Persist Security Info=False;User ID=${var.sql_admin_username};Password=${random_password.sql_admin[each.key].result};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.regional[each.key].id
}

resource "azurerm_service_plan" "regional" {
  for_each            = local.regions
  name                = "${var.resource_prefix}-${each.key}-asp-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  os_type             = "Linux"
  sku_name            = var.app_service_sku
  tags                = merge(var.tags, { RegionRole = each.key })
}

resource "azurerm_linux_web_app" "regional" {
  for_each            = local.regions
  name                = "${var.resource_prefix}-${each.key}-app-${random_string.suffix.result}"
  location            = each.value.location
  resource_group_name = azurerm_resource_group.main.name
  service_plan_id     = azurerm_service_plan.regional[each.key].id
  https_only          = true
  tags                = merge(var.tags, { RegionRole = each.key })

  site_config {
    always_on         = var.app_service_always_on
    health_check_path = var.health_check_path

    application_stack {
      dotnet_version = var.dotnet_version
    }
  }

  app_settings = {
    "APPINSIGHTS_INSTRUMENTATIONKEY"             = azurerm_application_insights.regional[each.key].instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING"      = azurerm_application_insights.regional[each.key].connection_string
    "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
    "ASPNETCORE_ENVIRONMENT"                     = var.environment
    "REGION_ROLE"                               = each.key
    "KEY_VAULT_URI"                             = azurerm_key_vault.regional[each.key].vault_uri
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_key_vault_access_policy" "web_app" {
  for_each     = local.regions
  key_vault_id = azurerm_key_vault.regional[each.key].id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_linux_web_app.regional[each.key].identity[0].principal_id

  secret_permissions = ["Get", "List"]
}

resource "azurerm_linux_web_app_slot" "staging" {
  for_each       = var.enable_staging_slot ? local.regions : {}
  name           = "staging"
  app_service_id = azurerm_linux_web_app.regional[each.key].id
  https_only     = true
  tags           = merge(var.tags, { RegionRole = each.key, Slot = "staging" })

  site_config {
    always_on = var.app_service_always_on

    application_stack {
      dotnet_version = var.dotnet_version
    }
  }

  app_settings = {
    "APPINSIGHTS_INSTRUMENTATIONKEY"             = azurerm_application_insights.regional[each.key].instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING"      = azurerm_application_insights.regional[each.key].connection_string
    "ApplicationInsightsAgent_EXTENSION_VERSION" = "~3"
    "ASPNETCORE_ENVIRONMENT"                     = "Staging"
    "REGION_ROLE"                               = each.key
  }
}

resource "azurerm_traffic_manager_azure_endpoint" "regional" {
  for_each           = local.regions
  name               = "${each.key}-web-endpoint"
  profile_id         = azurerm_traffic_manager_profile.main.id
  target_resource_id = azurerm_linux_web_app.regional[each.key].id
  priority           = each.value.priority
  weight             = 100
  enabled            = true
  always_serve_enabled = false
}