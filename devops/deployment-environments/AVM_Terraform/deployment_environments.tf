# Azure Deployment Environments — Dev Center + Project
# azurerm_dev_center and azurerm_dev_center_project are available in azurerm 3.x

module "devcenter_this" {
  source  = "Azure/avm-res-devcenter-devcenter/azurerm"
  version = "0.2.0"

  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
  dev_center_name     = local.devcenter_name
  dev_center_identity = { type = "SystemAssigned" }
}

resource "azurerm_dev_center_project" "this" {
  name                = local.project_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  dev_center_id       = module.devcenter_this.resource_id
  description         = "Deployment Environments project for ${var.workload}"

  maximum_dev_boxes_per_user = 3

  tags = local.tags
}
