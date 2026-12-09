output "ddos_plan_id" {
  value = module.ddos_main.resource_id
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}
