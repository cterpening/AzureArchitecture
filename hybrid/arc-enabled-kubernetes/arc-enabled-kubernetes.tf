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

resource "azurerm_arc_kubernetes_cluster" "main" {
  name                         = "arc-k8s-${var.project_name}-${local.resource_suffix}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  agent_public_key_certificate = var.agent_public_key_certificate

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags
}

resource "azurerm_arc_kubernetes_cluster_extension" "flux" {
  name           = "flux-ext"
  cluster_id     = azurerm_arc_kubernetes_cluster.main.id
  extension_type = "microsoft.flux"
  release_train  = "stable"
  version        = null

  identity {
    type = "SystemAssigned"
  }
}