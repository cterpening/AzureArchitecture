output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "lb_id" {
  value = module.lb_main.resource_id
}

output "lb_frontend_ip" {
  value = data.azurerm_lb.main_export.frontend_ip_configuration[0].private_ip_address
}
