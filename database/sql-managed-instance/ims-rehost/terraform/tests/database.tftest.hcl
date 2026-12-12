mock_provider "azurerm" {}
variables {
  managed_instance_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/pilot/providers/Microsoft.Sql/managedInstances/private-mi"
  database_name       = "IMSPilotTrial"
}
run "private_mi_database" {
  command = plan
  assert {
    condition     = azurerm_mssql_managed_database.pilot.managed_instance_id == var.managed_instance_id && azurerm_mssql_managed_database.pilot.name == "IMSPilotTrial"
    error_message = "IMSql must use the requested isolated database on the existing MI."
  }
}
run "reject_shared_name" {
  command = plan
  variables { database_name = "master" }
  expect_failures = [var.database_name]
}
