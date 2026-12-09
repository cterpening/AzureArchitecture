# Resource Group for AKS Baseline
resource "azurerm_resource_group" "aks" {
  name     = var.resource_group_name
  location = local.location
  tags     = var.tags
}
