# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "registry_main" {
  source  = "Azure/avm-res-containerregistry-registry/azurerm"
  version = "0.9.0"

  name                          = "acr${replace(var.workload, "-", "")}${var.environment}"
  resource_group_name           = azurerm_resource_group.main.name
  location                      = azurerm_resource_group.main.location
  tags                          = local.tags
  enable_telemetry              = var.enable_avm_telemetry
  sku                           = "Standard"
  admin_enabled                 = false
  public_network_access_enabled = true
  zone_redundancy_enabled       = false
  network_rule_bypass_option    = "AzureServices"
  retention_policy_in_days      = null
  managed_identities            = { system_assigned = true }
}

resource "azurerm_container_registry_task" "build" {
  name                  = "task-build-image"
  container_registry_id = module.registry_main.resource_id
  tags                  = local.tags

  platform {
    os = "Linux"
  }

  docker_step {
    dockerfile_path      = "hello-world.dockerfile"
    context_path         = "https://github.com/Azure-Samples/acr-tasks.git"
    context_access_token = var.context_access_token
    image_names          = ["myapp:{{.Run.ID}}"]
  }

  timer_trigger {
    name     = "daily-build"
    schedule = "0 2 * * *"
  }
}
