mock_provider "azurerm" {}
mock_provider "random" {}
mock_provider "time" {}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
}

override_resource {
  target          = module.vault_main.azapi_resource.this
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dr/providers/Microsoft.RecoveryServices/vaults/primary" }
}

variables {
  independent_copy = {
    guard_id       = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-sec/providers/Microsoft.DataProtection/resourceGuards/guard-east"
    operator_group = "10000000-0000-0000-0000-000000000001"
  }
  vm_ids                = ["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-data/providers/Microsoft.Compute/virtualMachines/staging"]
  retention_daily_count = 30
}

run "protected_staging_vm" {
  command = plan
  assert {
    condition = (
      module.vault_main.resource.body.properties.securitySettings.immutabilitySettings.state == "Unlocked" &&
      azurerm_recovery_services_vault_resource_guard_association.copy[0].vault_id == module.vault_main.resource_id &&
      azurerm_recovery_services_vault_resource_guard_association.copy[0].resource_guard_id == var.independent_copy.guard_id &&
      azurerm_role_assignment.copy_operator[0].scope == module.vault_main.resource_id &&
      azurerm_role_assignment.copy_operator[0].role_definition_name == "Backup Operator" &&
      one(values(azurerm_backup_protected_vm.main)).source_vm_id == one(var.vm_ids) &&
      one(azurerm_backup_policy_vm.main.retention_daily).count == 30
    )
    error_message = "Verify independent retention, the guarded vault, operator role and regional staging VM."
  }
}

run "lock_after_review" {
  command = plan
  variables {
    independent_copy = {
      guard_id        = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/rg-sec/providers/Microsoft.DataProtection/resourceGuards/guard-east"
      operator_group  = "10000000-0000-0000-0000-000000000001"
      lock_after_test = true
    }
  }
  assert {
    condition     = module.vault_main.resource.body.properties.securitySettings.immutabilitySettings.state == "Locked"
    error_message = "The reviewed lock must set irreversible vault immutability."
  }
}

run "reject_short_retention" {
  command = plan
  variables { retention_daily_count = 7 }
  expect_failures = [var.independent_copy]
}
