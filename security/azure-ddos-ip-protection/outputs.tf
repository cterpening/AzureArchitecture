output "ddos_plan_id" {
  value = azurerm_network_ddos_protection_plan.main.id
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}