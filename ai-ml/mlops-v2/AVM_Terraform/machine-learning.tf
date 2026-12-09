module "ml_main" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                          = local.aml_workspace_name
  location                      = azurerm_resource_group.main.location
  resource_group_name           = azurerm_resource_group.main.name
  tags                          = local.common_tags
  managed_identities            = { system_assigned = true }
  public_network_access_enabled = true
  application_insights          = { resource_id = azurerm_application_insights.main.id }
  key_vault                     = { resource_id = azurerm_key_vault.main.id }
  storage_account               = { resource_id = azurerm_storage_account.main.id }
  container_registry            = { resource_id = azurerm_container_registry.main.id }
  enable_telemetry              = var.enable_avm_telemetry
}

resource "azurerm_machine_learning_compute_cluster" "main" {
  name                          = "cc-${var.project_name}-${var.environment}"
  location                      = azurerm_resource_group.main.location
  machine_learning_workspace_id = module.ml_main.resource_id
  vm_priority                   = var.compute_cluster_vm_priority
  vm_size                       = var.compute_cluster_vm_size

  scale_settings {
    min_node_count                       = var.compute_cluster_min_nodes
    max_node_count                       = var.compute_cluster_max_nodes
    scale_down_nodes_after_idle_duration = "PT15M"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_machine_learning_compute_instance" "main" {
  count                         = var.enable_compute_instance ? 1 : 0
  name                          = "ci-${var.project_name}-${var.environment}"
  machine_learning_workspace_id = module.ml_main.resource_id
  virtual_machine_size          = var.compute_instance_vm_size

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}
