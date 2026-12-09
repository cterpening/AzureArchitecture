output "vnet_id" { value = azurerm_virtual_network.main.id }
output "vnet_name" { value = azurerm_virtual_network.main.name }
output "subnet_ids" { value = { for tier in keys(local.rules) : tier => "${azurerm_virtual_network.main.id}/subnets/${tier}-subnet" } }
output "nsg_ids" { value = { for tier, nsg in azurerm_network_security_group.tier : tier => nsg.id } }
