mock_provider "azurerm" {}
variables {
  prefix              = "prd"
  resource_group_name = "sap-rg"
  location            = "eastus2"
  app_subnet_id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/sap/subnets/app"
  database_subnet_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/sap/subnets/db"
  observer_subnet_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/sap/subnets/observer"
  ssh_public_key      = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDD9Leb+zoHJpNh3pVltsIX6HETerhqKKEIE1vpf8qN0uFZcogb9XTUeThyhB429DoF635k8CXOIPt59Bl71cxqOaCOxrdu5XOPPAOU/Ki4OndjZrFOJmOhYLN6odCguVtRQF4f5VnP6rwrn/PrQK9AXysax/RriYR/iRZS2HJHp4cWZ7+eFAF73rwRVCtcIL5OG/nVvnOdgqYaxywoZEaMM0bf/GBm1rn7QW/eE2T3toq0nx6pR/5fmXcgdw1qSZ60y5aSnB02VpPBuTCWpRjtLIKN6vjJ/S8aiRce9OdyZspMgkBuTs+USNv5l1DU9jToWZiC5K5v4qkNYGswTSqZ"
  profiles = { for role in ["dispatcher", "central", "application", "database", "observer"] : role => {
    image_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/images/providers/Microsoft.Compute/galleries/sap/images/${role}/versions/2.0.1"
    size     = role == "database" ? "Standard_E32ds_v5" : "Standard_D8s_v5"
  } }
  disk_gib                   = { data = 1024, redo_a = 128, redo_b = 128, recovery = 2048 }
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/log"
}
run "oracle_pair_and_sap" {
  command = plan
  assert {
    condition = (
      length(azurerm_linux_virtual_machine.host) == 10 && length(azurerm_managed_disk.oracle) == 8 &&
      length(azurerm_monitor_diagnostic_setting.host_metrics) == 10 &&
      alltrue([for role in keys(var.profiles) : azurerm_linux_virtual_machine.host["${role}-1"].zone != azurerm_linux_virtual_machine.host["${role}-2"].zone]) &&
      azurerm_linux_virtual_machine.host["database-1"].source_image_id == var.profiles["database"].image_id &&
      one(azurerm_network_interface.host["database-2"].ip_configuration).subnet_id == var.database_subnet_id &&
      one(azurerm_network_interface.host["observer-1"].ip_configuration).subnet_id == var.observer_subnet_id &&
      alltrue([for key, disk in azurerm_managed_disk.oracle :
        disk.zone == azurerm_linux_virtual_machine.host[local.disks[key].node].zone &&
        disk.disk_size_gb == var.disk_gib[local.disks[key].kind] &&
        azurerm_virtual_machine_data_disk_attachment.oracle[key].lun == local.disks[key].lun &&
      azurerm_virtual_machine_data_disk_attachment.oracle[key].caching == "None"])
    )
    error_message = "Each role needs two private zonal hosts, with independent identically placed Oracle storage."
  }
}
run "same_zone_rejected" {
  command = plan
  variables { zones = ["1", "1"] }
  expect_failures = [var.zones]
}

run "shared_observer_subnet_rejected" {
  command = plan
  variables {
    observer_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/net/providers/Microsoft.Network/virtualNetworks/sap/subnets/db"
  }
  expect_failures = [azurerm_network_interface.host]
}
