mock_provider "azurerm" {}
mock_provider "azapi" {}

variables {
  multitier_recovery = {
    dns_label      = "receipts-dr"
    primary_host   = "east.example.test"
    secondary_host = "west.example.test"
    data_items     = ["database"]
    business_items = ["api-a", "api-b"]
    web_items      = ["web"]
  }
}

override_resource {
  target          = azurerm_recovery_services_vault.asr
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dr/providers/Microsoft.RecoveryServices/vaults/vault" }
}
override_resource {
  target          = azurerm_site_recovery_protection_container.primary
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dr/providers/Microsoft.RecoveryServices/vaults/vault/replicationFabrics/primary/replicationProtectionContainers/container" }
}
run "recover_database_before_business_and_web" {
  command = plan
  assert {
    condition = (
      endswith(one(azurerm_site_recovery_replication_recovery_plan.multitier[0].boot_recovery_group[0].replicated_protected_items), "/database") &&
      length(azurerm_site_recovery_replication_recovery_plan.multitier[0].boot_recovery_group[0].post_action) == 1 &&
      length(azurerm_site_recovery_replication_recovery_plan.multitier[0].boot_recovery_group[1].replicated_protected_items) == 2 &&
      endswith(one(azurerm_site_recovery_replication_recovery_plan.multitier[0].boot_recovery_group[2].replicated_protected_items), "/web") &&
      one(azurerm_traffic_manager_profile.multitier[0].monitor_config).path == "/ready" &&
      azurerm_traffic_manager_profile.multitier[0].traffic_routing_method == "Priority" &&
      azurerm_traffic_manager_external_endpoint.region["secondary"].priority == 2 &&
      azurerm_traffic_manager_external_endpoint.region["primary"].target == var.multitier_recovery.primary_host
    )
    error_message = "Check database approval, boot order and the regional HTTPS traffic priorities."
  }
}
run "reject_duplicate_tier_members" {
  command = plan
  variables {
    multitier_recovery = {
      dns_label      = "bad"
      primary_host   = "a.example.test"
      secondary_host = "b.example.test"
      data_items     = ["same"]
      business_items = ["same"]
      web_items      = ["web"]
    }
  }
  expect_failures = [var.multitier_recovery]
}
