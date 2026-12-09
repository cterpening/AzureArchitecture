# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "group_main" {
  source  = "Azure/avm-res-containerinstance-containergroup/azurerm"
  version = "0.3.0"

  name                = "aci-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  restart_policy      = "OnFailure"
  tags                = local.tags
  containers = {
    app = {
      image  = "mcr.microsoft.com/azuredocs/aci-helloworld:latest"
      cpu    = "0.5"
      memory = "1.5"
      ports = [{
        port     = 80
        protocol = "TCP"
      }]
    }
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  exposed_ports = [{
    port     = 80
    protocol = "TCP"
  }]
  enable_telemetry = var.enable_avm_telemetry
}
