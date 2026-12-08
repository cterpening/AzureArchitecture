# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_resource_group" "secondary" {
  name     = local.resource_group_name
  location = var.location_secondary
  tags     = local.tags
}

resource "azurerm_container_registry" "main" {
  name                = replace("acr${var.workload}${var.environment}", "-", "")
  resource_group_name = azurerm_resource_group.primary.name
  location            = azurerm_resource_group.primary.location
  sku                 = "Premium"
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }

  georeplications {
    location                = var.location_secondary
    zone_redundancy_enabled = false
  }
}

resource "azurerm_kubernetes_cluster" "primary" {
  name                = "aks-${var.workload}-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  dns_prefix          = "${var.workload}-primary"
  tags                = local.tags

  default_node_pool {
    name       = "systempool"
    node_count = 3
    vm_size    = "Standard_D4s_v3"
    zones      = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
}

resource "azurerm_kubernetes_cluster" "secondary" {
  name                = "aks-${var.workload}-secondary-${var.environment}"
  location            = azurerm_resource_group.secondary.location
  resource_group_name = azurerm_resource_group.secondary.name
  dns_prefix          = "${var.workload}-secondary"
  tags                = local.tags

  default_node_pool {
    name       = "systempool"
    node_count = 3
    vm_size    = "Standard_D4s_v3"
    zones      = ["1", "2", "3"]
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }
}

resource "azurerm_traffic_manager_profile" "main" {
  name                   = "tm-${var.workload}-${var.environment}"
  resource_group_name    = azurerm_resource_group.primary.name
  traffic_routing_method = "Priority"
  tags                   = local.tags

  dns_config {
    relative_name = "${var.workload}-${var.environment}"
    ttl           = 30
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
  }
}