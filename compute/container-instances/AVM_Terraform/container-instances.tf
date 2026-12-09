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

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.0.0.0/16"]
  tags                = local.common_tags
}

resource "azurerm_subnet" "aci" {
  name                 = "snet-aci"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.1.0/24"]

  delegation {
    name = "aci"
    service_delegation {
      name = "Microsoft.ContainerInstance/containerGroups"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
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

resource "azurerm_role_assignment" "aci_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.aci.principal_id
}

module "group_web" {
  source  = "Azure/avm-res-containerinstance-containergroup/azurerm"
  version = "0.3.0"

  name                = "aci-web-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  subnet_ids          = [azurerm_subnet.aci.id]
  os_type             = "Linux"
  restart_policy      = "OnFailure"
  tags                = local.common_tags
  containers = {
    web = {
      image  = "${azurerm_container_registry.main.login_server}/${var.container_image}"
      cpu    = var.container_cpu
      memory = var.container_memory_gb
      ports = [{
        port     = 80
        protocol = "TCP"
      }]
      environment_variables = {
        ENVIRONMENT = var.environment
      }
    }
  }
  managed_identities = {
    system_assigned            = false
    user_assigned_resource_ids = [azurerm_user_assigned_identity.aci.id]
  }
  image_registry_credential = {
    registry = {
      server                    = azurerm_container_registry.main.login_server
      user_assigned_identity_id = azurerm_user_assigned_identity.aci.id
    }
  }
  diagnostics_log_analytics = var.enable_monitoring ? { workspace_id = azurerm_log_analytics_workspace.main[0].workspace_id, workspace_key = azurerm_log_analytics_workspace.main[0].primary_shared_key } : null
  exposed_ports = [{
    port     = 80
    protocol = "TCP"
  }]
  enable_telemetry = var.enable_avm_telemetry
}

resource "azurerm_container_group" "init" {
  name                = "aci-init-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  ip_address_type     = "None"
  os_type             = "Linux"
  restart_policy      = "Never"
  tags                = local.common_tags

  container {
    name   = "init-job"
    image  = "mcr.microsoft.com/azure-cli:latest"
    cpu    = 0.5
    memory = 0.5

    commands = ["/bin/sh", "-c", "echo 'init completed'"]

    environment_variables = {
      ENVIRONMENT = var.environment
    }
  }
}
