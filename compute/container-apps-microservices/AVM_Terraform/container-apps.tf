# ---------------------------------------------------------------------------
# VNet for Container Apps Environment (VNet injection)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_address_space]
  tags                = local.common_tags
}

resource "azurerm_subnet" "cae" {
  name                 = "snet-cae"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.cae_subnet_prefix]

  delegation {
    name = "Microsoft.App.environments"
    service_delegation {
      name = "Microsoft.App/environments"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action"
      ]
    }
  }
}

# ---------------------------------------------------------------------------
# Log Analytics
# ---------------------------------------------------------------------------


resource "azurerm_application_insights" "main" {
  name                = local.app_insights_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  workspace_id        = one(azurerm_log_analytics_workspace.main[*].id)
  application_type    = "web"
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# Container Apps Environment (VNet-injected)
# ---------------------------------------------------------------------------

module "environment_main" {
  source  = "Azure/avm-res-app-managedenvironment/azurerm"
  version = "0.2.1"

  name                                       = local.cae_name
  resource_group_name                        = azurerm_resource_group.main.name
  location                                   = azurerm_resource_group.main.location
  infrastructure_subnet_id                   = azurerm_subnet.cae.id
  tags                                       = local.common_tags
  log_analytics_workspace_destination        = var.enable_monitoring ? "log-analytics" : "none"
  log_analytics_workspace_customer_id        = one(azurerm_log_analytics_workspace.main[*].workspace_id)
  log_analytics_workspace_primary_shared_key = one(azurerm_log_analytics_workspace.main[*].primary_shared_key)
  enable_telemetry                           = var.enable_avm_telemetry
}

# ---------------------------------------------------------------------------
# Container Apps — one per entry in var.container_apps
# ---------------------------------------------------------------------------

resource "azurerm_container_app" "apps" {
  for_each                     = var.container_apps
  name                         = "ca-${each.key}-${var.project_name}-${var.environment}"
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = module.environment_main.resource_id
  revision_mode                = "Single"
  tags                         = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }

  template {
    min_replicas = each.value.min_replicas
    max_replicas = each.value.max_replicas

    container {
      name   = each.key
      image  = each.value.image
      cpu    = each.value.cpu
      memory = each.value.memory

      dynamic "env" {
        for_each = each.value.env_vars
        content {
          name  = env.key
          value = env.value
        }
      }
    }
  }

  ingress {
    external_enabled = each.key == "frontend" ? true : false
    target_port      = 80
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
}
