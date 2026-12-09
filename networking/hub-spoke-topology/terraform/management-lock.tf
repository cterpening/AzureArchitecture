# Management Lock for Resource Group
resource "azurerm_management_lock" "resource_group" {
  count      = var.enable_resource_lock ? 1 : 0
  name       = "lock-network-topology"
  scope      = azurerm_resource_group.network.id
  lock_level = "CanNotDelete"
  notes      = "Protects hub-spoke networking resources from accidental deletion."
}