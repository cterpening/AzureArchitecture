# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                            = local.storage_name
  resource_group_name             = azurerm_resource_group.main.name
  location                        = azurerm_resource_group.main.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  allow_nested_items_to_be_public = true
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  tags                            = local.tags
}

resource "azurerm_storage_container" "main" {
  name                  = "hdinsight"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_hdinsight_hadoop_cluster" "main" {
  name                = "hdi-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  cluster_version     = "5.1"
  tier                = "Standard"

  tls_min_version = "1.2"

  component_version {
    hadoop = "3.3"
  }

  gateway {
    password = var.gateway_password
    username = "hdiadmin"
  }

  storage_account {
    is_default            = true
    storage_account_key   = azurerm_storage_account.main.primary_access_key
    storage_container_url = azurerm_storage_container.main.url
  }

  roles {
    head_node {
      vm_size  = var.head_node_vm_size
      username = "hdissh"
      password = var.node_password
    }
    worker_node {
      target_instance_count = 2
      vm_size               = var.worker_node_vm_size
      username              = "hdissh"
      password              = var.node_password
    }
    zookeeper_node {
      vm_size  = "Standard_A2_V2"
      username = "hdissh"
      password = var.node_password
    }
  }

  tags = local.tags
}