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

resource "azurerm_cdn_frontdoor_profile" "main" {
  name                = "afd-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.primary.name
  sku_name            = "Premium_AzureFrontDoor"
  tags                = local.tags
}

resource "azurerm_kubernetes_cluster" "primary" {
  name                = "aks-${var.workload}-primary-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  dns_prefix          = "${var.workload}-primary"
  tags                = local.tags

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode = "Manual"
  }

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

  oidc_issuer_enabled = false

  node_provisioning_profile {
    mode = "Manual"
  }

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

resource "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.primary.location
  resource_group_name = azurerm_resource_group.primary.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  tags                = local.tags

  multiple_write_locations_enabled = true

  consistency_policy {
    consistency_level       = "BoundedStaleness"
    max_interval_in_seconds = 10
    max_staleness_prefix    = 200
  }

  geo_location {
    location          = local.location
    failover_priority = 0
    zone_redundant    = true
  }

  geo_location {
    location          = var.location_secondary
    failover_priority = 1
    zone_redundant    = true
  }

  identity {
    type = "SystemAssigned"
  }
}