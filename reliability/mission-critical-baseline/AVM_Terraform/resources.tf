# ---------------------------------------------------------------------------
# Resource Groups — one per stamp + shared
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "primary" {
  name     = "rg-${var.project_name}-primary-${local.resource_suffix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_resource_group" "secondary" {
  name     = "rg-${var.project_name}-secondary-${local.resource_suffix}"
  location = var.secondary_location
  tags     = merge(local.common_tags, { Stamp = "secondary" })
}

resource "azurerm_resource_group" "global" {
  name     = "rg-${var.project_name}-global-${local.resource_suffix}"
  location = var.location
  tags     = merge(local.common_tags, { Stamp = "global" })
}

# ---------------------------------------------------------------------------
# Log Analytics Workspace (primary region)
# ---------------------------------------------------------------------------


# ---------------------------------------------------------------------------
# Front Door — global load balancer with WAF
# ---------------------------------------------------------------------------

resource "azurerm_cdn_frontdoor_profile" "main" {
  name                = "afd-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.global.name
  sku_name            = "Premium_AzureFrontDoor"
  tags                = local.common_tags
}

resource "azurerm_cdn_frontdoor_endpoint" "main" {
  name                     = "fde-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id
  tags                     = local.common_tags
}

resource "azurerm_cdn_frontdoor_firewall_policy" "main" {
  name                              = "waf${var.project_name}${local.resource_suffix}"
  resource_group_name               = azurerm_resource_group.global.name
  sku_name                          = azurerm_cdn_frontdoor_profile.main.sku_name
  enabled                           = true
  mode                              = "Prevention"
  redirect_url                      = "https://www.microsoft.com"
  custom_block_response_status_code = 403
  tags                              = local.common_tags

  managed_rule {
    type    = "DefaultRuleSet"
    version = "1.0"
    action  = "Block"
  }
}

resource "azurerm_cdn_frontdoor_security_policy" "main" {
  name                     = "sec-${var.project_name}-${local.resource_suffix}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.main.id

  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.main.id
      association {
        domain {
          cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.main.id
        }
        patterns_to_match = ["/*"]
      }
    }
  }
}

# ---------------------------------------------------------------------------
# Key Vault (primary region)
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name        = azurerm_resource_group.primary.name
  location                   = azurerm_resource_group.primary.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "premium"
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  tags                       = local.common_tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

resource "azurerm_key_vault_access_policy" "aks_primary" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = module.cluster_primary.kubelet_identity.objectId

  secret_permissions = ["Get", "List"]
  key_permissions    = ["Get", "List", "UnwrapKey", "WrapKey"]
}

# ---------------------------------------------------------------------------
# AKS — Primary stamp
# ---------------------------------------------------------------------------

module "cluster_primary" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.project_name}-primary-${local.resource_suffix}"
  location   = azurerm_resource_group.primary.location
  dns_prefix = "${var.project_name}-primary"
  tags       = local.common_tags
  parent_id  = azurerm_resource_group.primary.id
  default_agent_pool = {
    name                = "system"
    vm_size             = var.aks_vm_size
    os_disk_size_gb     = 128
    enable_auto_scaling = true
    min_count           = var.aks_node_count
    max_count           = var.aks_node_count * 3
    count_of            = var.aks_node_count
    availability_zones  = ["1", "2", "3"]
  }
  network_profile = {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac             = true
  addon_profile_oms_agent = var.enable_monitoring ? { enabled = true, config = { log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.main[0].id } } : null
  enable_telemetry        = var.enable_avm_telemetry
}

# AKS user node pool (workload)
resource "azurerm_kubernetes_cluster_node_pool" "user_primary" {
  name                  = "user"
  kubernetes_cluster_id = module.cluster_primary.resource_id
  vm_size               = var.aks_vm_size
  node_count            = var.aks_node_count
  zones                 = ["1", "2", "3"]
  enable_auto_scaling   = true
  min_count             = var.aks_node_count
  max_count             = var.aks_node_count * 3
  tags                  = local.common_tags
}

# ---------------------------------------------------------------------------
# AKS — Secondary stamp
# ---------------------------------------------------------------------------

module "cluster_secondary" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.project_name}-secondary-${local.resource_suffix}"
  location   = azurerm_resource_group.secondary.location
  dns_prefix = "${var.project_name}-secondary"
  tags       = merge(local.common_tags, { "Stamp" : "secondary" })
  parent_id  = azurerm_resource_group.secondary.id
  default_agent_pool = {
    name                = "system"
    vm_size             = var.aks_vm_size
    os_disk_size_gb     = 128
    enable_auto_scaling = true
    min_count           = var.aks_node_count
    max_count           = var.aks_node_count * 3
    count_of            = var.aks_node_count
    availability_zones  = ["1", "2", "3"]
  }
  network_profile = {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac             = true
  addon_profile_oms_agent = var.enable_monitoring ? { enabled = true, config = { log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.main[0].id } } : null
  enable_telemetry        = var.enable_avm_telemetry
}

# ---------------------------------------------------------------------------
# Cosmos DB — globally distributed, multi-region write
# ---------------------------------------------------------------------------

resource "azurerm_cosmosdb_account" "main" {
  name                = "cosmos-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.global.name
  location            = azurerm_resource_group.global.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  tags                = local.common_tags

  consistency_policy {
    consistency_level = var.cosmos_consistency_level
  }

  geo_location {
    location          = var.location
    failover_priority = 0
    zone_redundant    = true
  }

  geo_location {
    location          = var.secondary_location
    failover_priority = 1
    zone_redundant    = true
  }

  capabilities {
    name = "EnableServerless"
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cosmosdb_sql_database" "main" {
  name                = "db-${var.project_name}"
  resource_group_name = azurerm_cosmosdb_account.main.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
}

resource "azurerm_cosmosdb_sql_container" "events" {
  name                = "events"
  resource_group_name = azurerm_cosmosdb_account.main.resource_group_name
  account_name        = azurerm_cosmosdb_account.main.name
  database_name       = azurerm_cosmosdb_sql_database.main.name
  partition_key_path  = "/tenantId"
}

# ---------------------------------------------------------------------------
# Event Hubs — health events
# ---------------------------------------------------------------------------

resource "azurerm_eventhub_namespace" "main" {
  name                = "evhns-${var.project_name}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.global.name
  location            = azurerm_resource_group.global.location
  sku                 = "Standard"
  capacity            = 2
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_eventhub" "health_events" {
  name                = "health-events"
  namespace_name      = azurerm_eventhub_namespace.main.name
  resource_group_name = azurerm_resource_group.global.name
  partition_count     = 4
  message_retention   = 7
}

# ---------------------------------------------------------------------------
# Diagnostic settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "aks_primary_diag" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-aks-primary-${local.resource_suffix}"
  target_resource_id         = module.cluster_primary.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "kube-apiserver"
  }
  enabled_log {
    category = "kube-controller-manager"
  }
  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_diagnostic_setting" "cosmos_diag" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-cosmos-${local.resource_suffix}"
  target_resource_id         = azurerm_cosmosdb_account.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "DataPlaneRequests"
  }
  metric {
    category = "Requests"
    enabled  = true
  }
}
