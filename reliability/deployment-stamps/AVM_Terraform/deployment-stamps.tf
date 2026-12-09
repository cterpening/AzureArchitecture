# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "global" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "traffic_main" {
  source   = "Azure/avm-res-network-trafficmanagerprofile/azurerm"
  version  = "0.2.0"
  location = azurerm_resource_group.global.location

  name                   = "tm-${var.workload}-${var.environment}"
  tags                   = local.tags
  enable_telemetry       = var.enable_avm_telemetry
  resource_group_name    = azurerm_resource_group.global.name
  traffic_routing_method = "Weighted"
  dns_config = {
    relative_name = "${var.workload}-${var.environment}"
    ttl           = 30
  }
  monitor_config = {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }
}

resource "azurerm_resource_group" "stamp" {
  for_each = { for s in local.stamps : s.name => s }
  name     = "rg-${var.workload}-stamp${each.key}-${var.environment}"
  location = local.location
  tags     = merge(local.tags, { StampIndex = each.key })
}

resource "azurerm_service_plan" "stamp" {
  for_each            = { for s in local.stamps : s.name => s }
  name                = "asp-${var.workload}-stamp${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.stamp[each.key].name
  location            = azurerm_resource_group.stamp[each.key].location
  os_type             = "Linux"
  sku_name            = "P1v3"
  tags                = merge(local.tags, { StampIndex = each.key })
}

resource "azurerm_linux_web_app" "stamp" {
  for_each            = { for s in local.stamps : s.name => s }
  name                = "app-${var.workload}-stamp${each.key}-${var.environment}"
  resource_group_name = azurerm_resource_group.stamp[each.key].name
  location            = azurerm_resource_group.stamp[each.key].location
  service_plan_id     = azurerm_service_plan.stamp[each.key].id
  tags                = merge(local.tags, { StampIndex = each.key })

  site_config {}

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_traffic_manager_azure_endpoint" "stamp" {
  for_each           = { for s in local.stamps : s.name => s }
  name               = "ep-stamp${each.key}"
  profile_id         = module.traffic_main.resource_id
  target_resource_id = azurerm_linux_web_app.stamp[each.key].id
  weight             = 100
}
