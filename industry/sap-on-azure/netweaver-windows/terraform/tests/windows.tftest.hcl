mock_provider "azurerm" {}
variables {
  prefix                     = jsondecode(file("tests/site.json")).prefix
  resource_group_name        = jsondecode(file("tests/site.json")).resource_group_name
  location                   = jsondecode(file("tests/site.json")).location
  layout                     = jsondecode(file("tests/site.json")).layout
  profiles                   = jsondecode(file("tests/site.json")).profiles
  admin_username             = jsondecode(file("tests/site.json")).admin_username
  sql_disk_gib               = jsondecode(file("tests/site.json")).sql_disk_gib
  log_analytics_workspace_id = jsondecode(file("tests/site.json")).log_analytics_workspace_id
  admin_password             = "FixtureOnly-0nPlanner!"
}
run "cluster_placement" {
  command = plan
  assert {
    condition = (length(azurerm_windows_virtual_machine.host) == 6 && alltrue([for k, node in azurerm_windows_virtual_machine.host :
      node.zone == var.layout.zones[endswith(k, "1") ? 0 : 1] && node.source_image_id == var.profiles[node.tags.SAPRole].image_id &&
      one(azurerm_network_interface.host[k].ip_configuration).subnet_id == (node.tags.SAPRole == "sql" ? var.layout.db_subnet_id : var.layout.app_subnet_id)]) &&
      keys(azurerm_network_interface_backend_address_pool_association.cluster) == ["central1", "central2", "sql1", "sql2"] &&
      length(azurerm_managed_disk.sql) == 4 && alltrue([for k, d in azurerm_virtual_machine_data_disk_attachment.sql :
      endswith(k, "-log") ? (d.lun == 1 && d.caching == "None") : (d.lun == 0 && d.caching == "ReadOnly")]) &&
      alltrue([for k, r in azurerm_lb_rule.listener : r.floating_ip_enabled && r.frontend_ip_configuration_name == k && r.frontend_port == (k == "sql" ? 1433 : 0)]) &&
    { for k, p in azurerm_lb_probe.listener : k => p.port } == { ascs = 62000, ers = 62001, sql = 59999 })
    error_message = "Expected separate Windows ASCS/ERS, SAP app and SQL pairs with three scoped listeners and zonal SQL data and log disks."
  }
}
run "reject_collocated_database" {
  command = plan
  variables { layout = merge(jsondecode(file("tests/site.json")).layout, { db_subnet_id = jsondecode(file("tests/site.json")).layout.app_subnet_id }) }
  expect_failures = [var.layout]
}
run "reject_colliding_listeners" {
  command = plan
  variables { layout = merge(jsondecode(file("tests/site.json")).layout, { ers_ip = jsondecode(file("tests/site.json")).layout.ascs_ip }) }
  expect_failures = [var.layout]
}
