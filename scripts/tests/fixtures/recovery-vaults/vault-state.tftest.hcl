# Seed an in-memory state so subsequent refreshes read the vault during planning.
run "create_protected_vault" {
  command = apply
  plan_options { target = [data.azapi_resource.backup_config] }
  override_data {
    target = data.azapi_resource.backup_config
    values = { output = { properties = { softDeleteFeatureState = "Enabled" } } }
  }
}

run "accept_always_on" {
  command = plan
  override_data {
    target = data.azapi_resource.backup_config
    values = { output = { properties = { softDeleteFeatureState = "AlwaysON" } } }
  }
}

run "reject_disabled" {
  command = plan
  override_data {
    target = data.azapi_resource.backup_config
    values = { output = { properties = { softDeleteFeatureState = "Disabled" } } }
  }
  expect_failures = [data.azapi_resource.backup_config]
}

run "reject_missing_state" {
  command = plan
  override_data {
    target = data.azapi_resource.backup_config
    values = { output = { properties = {} } }
  }
  expect_failures = [data.azapi_resource.backup_config]
}
