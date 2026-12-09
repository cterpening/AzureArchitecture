module "devcenter_main" {
  source  = "Azure/avm-res-devcenter-devcenter/azurerm"
  version = "0.2.0"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
  dev_center_name     = local.devcenter_name
  dev_center_identity = { type = "SystemAssigned" }
}

resource "azurerm_dev_center_project" "main" {
  name                = local.project_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  dev_center_id       = module.devcenter_main.resource_id
  tags                = local.tags
}
