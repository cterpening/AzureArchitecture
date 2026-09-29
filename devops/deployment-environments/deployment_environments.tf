# Azure Deployment Environments — Dev Center + Project
# azurerm_dev_center and azurerm_dev_center_project are available in azurerm 3.x

resource "azurerm_dev_center" "this" {
  name                = local.devcenter_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

resource "azurerm_dev_center_project" "this" {
  name                = local.project_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  dev_center_id       = azurerm_dev_center.this.id
  description         = "Deployment Environments project for ${var.workload}"

  maximum_dev_boxes_per_user = 3

  tags = local.tags
}
