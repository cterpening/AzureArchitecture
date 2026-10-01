# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_storage_account" "main" {
  name                     = local.storage_name
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  is_hns_enabled           = true
  min_tls_version          = "TLS1_2"
  tags                     = local.tags
}

resource "azurerm_storage_container" "main" {
  name                  = "hdinsight"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_hdinsight_hadoop_cluster" "main" {
  name                = "hdi-${local.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  cluster_version     = "4.0"
  tier                = "Standard"

  component_version {
    hadoop = "3.1"
  }

  gateway {
    password = "HdiGateway@123!"
    username = "hdiadmin"
  }

  storage_account {
    is_default           = true
    storage_account_key  = azurerm_storage_account.main.primary_access_key
    storage_container_id = azurerm_storage_container.main.id
  }

  roles {
    head_node {
      vm_size  = "Standard_D3_V2"
      username = "hdissh"
      password = "HdiSsh@123!"
    }
    worker_node {
      target_instance_count = 2
      vm_size               = "Standard_D3_V2"
      username              = "hdissh"
      password              = "HdiSsh@123!"
    }
    zookeeper_node {
      vm_size  = "Standard_A2_V2"
      username = "hdissh"
      password = "HdiSsh@123!"
    }
  }

  tags = local.tags
}