# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cluster_main" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name       = "aks-${var.workload}-${var.environment}"
  location   = azurerm_resource_group.main.location
  dns_prefix = "aks-${var.workload}-${var.environment}"
  tags       = local.tags
  parent_id  = azurerm_resource_group.main.id
  default_agent_pool = {
    name     = "system"
    vm_size  = "Standard_L8s_v3"
    count_of = 3
  }
  network_profile = {
    network_plugin    = "kubenet"
    load_balancer_sku = "standard"
    outbound_type     = "loadBalancer"
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac      = true
  enable_telemetry = var.enable_avm_telemetry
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
        scope      = module.cluster_main.resource_id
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

  depends_on = [module.cluster_main]
}
