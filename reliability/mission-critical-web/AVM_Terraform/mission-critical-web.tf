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

module "cluster_primary" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.workload}-primary-${var.environment}"
  location   = azurerm_resource_group.primary.location
  dns_prefix = "${var.workload}-primary"
  tags       = local.tags
  parent_id  = azurerm_resource_group.primary.id
  default_agent_pool = {
    name               = "systempool"
    vm_size            = "Standard_D4s_v3"
    count_of           = 3
    availability_zones = ["1", "2", "3"]
  }
  network_profile = {
    network_plugin    = "kubenet"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = false
    user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id]
  }
  enable_rbac      = true
  enable_telemetry = var.enable_avm_telemetry
}

module "cluster_secondary" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.workload}-secondary-${var.environment}"
  location   = azurerm_resource_group.secondary.location
  dns_prefix = "${var.workload}-secondary"
  tags       = local.tags
  parent_id  = azurerm_resource_group.secondary.id
  default_agent_pool = {
    name               = "systempool"
    vm_size            = "Standard_D4s_v3"
    count_of           = 3
    availability_zones = ["1", "2", "3"]
  }
  network_profile = {
    network_plugin    = "kubenet"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = false
    user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id]
  }
  enable_rbac      = true
  enable_telemetry = var.enable_avm_telemetry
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
