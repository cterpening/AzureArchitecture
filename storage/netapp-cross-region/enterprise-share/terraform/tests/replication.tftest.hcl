mock_provider "azurerm" {}
override_resource {
  target          = azurerm_netapp_volume.primary
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-primary/providers/Microsoft.NetApp/netAppAccounts/primary/capacityPools/gold/volumes/enterprise-primary" }
}

variables {
  sites = {
    primary   = { location = "eastus", resource_group = "rg-primary", account = "primary", pool = "gold", subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/east/subnets/anf" }
    secondary = { location = "westus2", resource_group = "rg-secondary", account = "secondary", pool = "gold", subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/west/subnets/anf" }
  }
}
run "smb_replication" {
  command = plan
  assert {
    condition = (
      alltrue([for vol in [azurerm_netapp_volume.primary, azurerm_netapp_volume.secondary] :
        toset(vol.protocols) == toset(["CIFS"]) && vol.security_style == "ntfs" && vol.service_level == "Premium" && vol.storage_quota_in_gb == 100
      ]) &&
      length(azurerm_monitor_diagnostic_setting.volume) == 0 &&
      alltrue([for vol in [azurerm_netapp_volume.primary, azurerm_netapp_volume.secondary] :
        vol.tags == tomap({ Environment = "dev", Workload = "enterprise", ManagedBy = "Terraform", Owner = "platform-team", CostCenter = "CC-000", DataClassification = "Internal" })
      ]) &&
      azurerm_netapp_volume.primary.subnet_id == var.sites.primary.subnet_id &&
      azurerm_netapp_volume.secondary.subnet_id == var.sites.secondary.subnet_id &&
      azurerm_netapp_volume.secondary.resource_group_name == var.sites.secondary.resource_group &&
      length(azurerm_netapp_volume.primary.data_protection_replication) == 0 &&
      one(azurerm_netapp_volume.secondary.data_protection_replication).remote_volume_resource_id == azurerm_netapp_volume.primary.id &&
      one(azurerm_netapp_volume.secondary.data_protection_replication).remote_volume_location == "eastus" &&
      one(azurerm_netapp_volume.secondary.data_protection_replication).endpoint_type == "dst" &&
      one(azurerm_netapp_volume.secondary.data_protection_replication).replication_frequency == "10minutes"
    )
    error_message = "Create the destination for the primary CIFS volume with distinct regional subnets and the requested schedule."
  }
}
run "daily_large_quota" {
  command = plan
  variables {
    replication_schedule = "daily"
    quota_gib            = 256
  }
  assert {
    condition = (
      azurerm_netapp_volume.primary.storage_quota_in_gb == 256 && azurerm_netapp_volume.secondary.storage_quota_in_gb == 256 &&
      one(azurerm_netapp_volume.secondary.data_protection_replication).replication_frequency == "daily"
    )
    error_message = "Honor the requested regional capacity and schedule."
  }
}
override_resource {
  target          = azurerm_netapp_volume.secondary
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-secondary/providers/Microsoft.NetApp/netAppAccounts/secondary/capacityPools/gold/volumes/enterprise-secondary" }
}

run "volume_metrics_and_tags" {
  command = plan
  variables {
    tags                       = { Owner = "file-services", Project = "recovery" }
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/ops/providers/Microsoft.OperationalInsights/workspaces/ops"
  }
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.volume["primary"].target_resource_id == azurerm_netapp_volume.primary.id &&
      azurerm_monitor_diagnostic_setting.volume["secondary"].target_resource_id == azurerm_netapp_volume.secondary.id &&
      alltrue([for setting in azurerm_monitor_diagnostic_setting.volume :
        setting.log_analytics_workspace_id == var.log_analytics_workspace_id && one(setting.enabled_metric).category == "AllMetrics"
      ]) &&
      alltrue([for vol in [azurerm_netapp_volume.primary, azurerm_netapp_volume.secondary] :
        vol.tags["Owner"] == "file-services" && vol.tags["Project"] == "recovery" && vol.tags["ManagedBy"] == "Terraform"
      ])
    )
    error_message = "Both tagged volumes must export their own metrics to the supplied workspace."
  }
}

run "reject_same_region" {
  command = plan
  variables {
    sites = merge(var.sites, { secondary = merge(var.sites.secondary, { location = var.sites.primary.location }) })
  }
  expect_failures = [var.sites]
}
