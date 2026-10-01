output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "lb_id" {
  value = azurerm_lb.main.id
}

output "lb_frontend_ip" {
  value = azurerm_lb.main.frontend_ip_configuration[0].private_ip_address
}