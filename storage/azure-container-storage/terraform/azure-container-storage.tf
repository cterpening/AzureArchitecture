# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_kubernetes_cluster" "main" {
  name                = "aks-${var.workload}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = "aks-${var.workload}-${var.environment}"
  oidc_issuer_enabled = var.oidc_issuer_enabled
  tags                = local.tags

  node_provisioning_profile {
    mode = "Manual"
  }

  default_node_pool {
    name       = "system"
    node_count = 3
    vm_size    = "Standard_L8s_v3"
  }

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_resource_group_template_deployment" "container_storage_ext" {
  name                = "acs-extension"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.KubernetesConfiguration/extensions"
        apiVersion = "2023-05-01"
        name       = "azurecontainerstorage"
        scope      = azurerm_kubernetes_cluster.main.id
        properties = {
          extensionType           = "microsoft.azurecontainerstorage"
          autoUpgradeMinorVersion = true
          releaseTrain            = "stable"
          configurationSettings = {
            "global.cli.activeControl" = "true"
          }
        }
      }
    ]
    outputs = {}
  })

  depends_on = [azurerm_kubernetes_cluster.main]
}