mock_provider "azurerm" {}
variables {
  prefix                     = "sp"
  resource_group_name        = "sp-rg"
  location                   = "eastus2"
  web_subnet_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/farm/subnets/web"
  app_subnet_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/farm/subnets/app"
  frontend_ip                = "10.0.2.4"
  admin_username             = "farmadmin"
  admin_password             = "Mock-Only!F1xture"
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log"
}
run "four_zonal_hosts" {
  command = plan
  assert {
    condition = (
      length(azurerm_windows_virtual_machine.farm) == 4 &&
      azurerm_windows_virtual_machine.farm["app2"].tags.SharePointMinRole == "ApplicationWithSearch" &&
      azurerm_windows_virtual_machine.farm["web1"].tags.SharePointMinRole == "WebFrontEndWithDistributedCache" &&
      azurerm_windows_virtual_machine.farm["app1"].zone != azurerm_windows_virtual_machine.farm["app2"].zone &&
      azurerm_windows_virtual_machine.farm["web1"].zone != azurerm_windows_virtual_machine.farm["web2"].zone &&
      keys(azurerm_network_interface_backend_address_pool_association.web) == ["web1", "web2"] &&
      one(azurerm_lb.web.frontend_ip_configuration).private_ip_address == var.frontend_ip &&
      azurerm_lb_rule.web.backend_port == 443 && one(azurerm_network_interface.farm["app1"].ip_configuration).subnet_id == var.app_subnet_id &&
      azurerm_monitor_diagnostic_setting.lb.log_analytics_workspace_id == var.log_analytics_workspace_id
    )
    error_message = "The private HTTPS frontend must select only the zonally separated WFE pair; application/search must remain separate."
  }
}
run "same_zone_rejected" {
  command = plan
  variables { zones = ["1", "1"] }
  expect_failures = [var.zones]
}
