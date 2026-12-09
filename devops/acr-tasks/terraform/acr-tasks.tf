# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_container_registry" "main" {
  name                = "acr${replace(var.workload, "-", "")}${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Standard"
  admin_enabled       = false
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_container_registry_task" "build" {
  name                  = "task-build-image"
  container_registry_id = azurerm_container_registry.main.id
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