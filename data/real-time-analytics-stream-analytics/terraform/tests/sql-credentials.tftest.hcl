mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "random" {}

override_resource {
  target          = azurerm_mssql_server.main
  override_during = plan
  values = {
    id                          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example/providers/Microsoft.Sql/servers/example"
    fully_qualified_domain_name = "example.database.windows.net"
  }
}

override_resource {
  target          = random_password.sql_admin
  override_during = plan
  values          = { result = "mock-generated-only" }
}

override_resource {
  target          = random_string.suffix
  override_during = plan
  values          = { result = "audit" }
}

run "generated_sql_password" {
  command = plan
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_mssql_server.main[0].administrator_login_password == random_password.sql_admin[0].result &&
      azurerm_stream_analytics_output_mssql.main[0].password == random_password.sql_admin[0].result &&
      strcontains(azurerm_key_vault_secret.sql_connection_string[0].value, "Password=${random_password.sql_admin[0].result};")
    )
    error_message = "The SQL server, streaming output and stored connection string must share the generated credential."
  }
}

run "supplied_sql_password" {
  command = plan
  variables {
    sql_admin_password = "mock-operator-value"
    enable_monitoring  = false
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      azurerm_mssql_server.main[0].administrator_login_password == var.sql_admin_password &&
      azurerm_stream_analytics_output_mssql.main[0].password == var.sql_admin_password &&
      strcontains(azurerm_key_vault_secret.sql_connection_string[0].value, "Password=${var.sql_admin_password};")
    )
    error_message = "The SQL server, streaming output and stored connection string must share the operator-supplied credential."
  }
}
