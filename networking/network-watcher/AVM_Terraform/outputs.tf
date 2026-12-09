output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "network_watcher_name" {
  value = azurerm_network_watcher.main.name
}

output "flow_log_id" {
  value = module.watcher_main.resource_flow_log["workload"].id
}
