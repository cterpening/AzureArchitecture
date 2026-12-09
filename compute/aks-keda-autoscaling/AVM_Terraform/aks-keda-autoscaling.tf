# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_container_registry" "main" {
  name                = "acr${var.project_name}${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  admin_enabled       = false
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

module "cluster_main" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.project_name}-${var.environment}-${local.resource_suffix}"
  location   = azurerm_resource_group.main.location
  dns_prefix = "${var.project_name}-${var.environment}"
  tags       = local.common_tags
  parent_id  = azurerm_resource_group.main.id
  default_agent_pool = {
    name                = "system"
    vm_size             = var.system_vm_size
    os_disk_size_gb     = 128
    enable_auto_scaling = true
    min_count           = var.system_node_count
    max_count           = var.system_node_count * 3
    count_of            = var.system_node_count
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
  enable_rbac = true
  addon_profile_key_vault_secrets_provider = {
    enabled = true
    config = {
      enable_secret_rotation = true
      rotation_poll_interval = "2m"
    }
  }
  workload_auto_scaler_profile = {
    keda = {
      enabled = true
    }
  }
  addon_profile_oms_agent = var.enable_monitoring ? { enabled = true, config = { log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.main[0].id } } : null
  enable_telemetry        = var.enable_avm_telemetry
}

resource "azurerm_kubernetes_cluster_node_pool" "workload" {
  name                  = "workload"
  kubernetes_cluster_id = module.cluster_main.resource_id
  vm_size               = var.workload_vm_size
  node_count            = 1
  enable_auto_scaling   = true
  min_count             = 0
  max_count             = var.workload_max_nodes
  zones                 = ["1", "2", "3"]
  os_disk_size_gb       = 128
  tags                  = local.common_tags
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = module.cluster_main.kubelet_identity.objectId
}

resource "azurerm_servicebus_namespace" "main" {
  name                = "sb-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  tags                = local.common_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_servicebus_queue" "workload" {
  name         = "workload-tasks"
  namespace_id = azurerm_servicebus_namespace.main.id

  max_delivery_count                   = 10
  dead_lettering_on_message_expiration = true
  lock_duration                        = "PT30S"
  default_message_ttl                  = "P7D"
}

resource "azurerm_role_assignment" "aks_sb_receiver" {
  scope                = azurerm_servicebus_namespace.main.id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = module.cluster_main.kubelet_identity.objectId
}

resource "azurerm_storage_account" "main" {
  name                     = "st${var.project_name}${local.resource_suffix}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags                     = local.common_tags

  identity {
    type = "SystemAssigned"
  }

  blob_properties {
    delete_retention_policy {
      days = 7
    }
  }
}

resource "azurerm_storage_container" "tasks" {
  name                  = "tasks"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_role_assignment" "aks_storage_reader" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.cluster_main.kubelet_identity.objectId
}

resource "azurerm_key_vault" "main" {
  name                      = "kv-${var.project_name}-${local.resource_suffix}"
  resource_group_name       = azurerm_resource_group.main.name
  location                  = azurerm_resource_group.main.location
  tenant_id                 = data.azurerm_client_config.current.tenant_id
  sku_name                  = "standard"
  purge_protection_enabled  = true
  enable_rbac_authorization = true
  tags                      = local.common_tags
}

resource "azurerm_role_assignment" "aks_kv_reader" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = module.cluster_main.key_vault_secrets_provider_identity.objectId
}
