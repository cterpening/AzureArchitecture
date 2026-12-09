mock_provider "azapi" {}
mock_provider "modtm" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000003"
      object_id = "00000000-0000-0000-0000-000000000004"
    }
  }
}
mock_provider "random" {}

variables {
  subscription_id         = "00000000-0000-0000-0000-000000000001"
  sql_aad_admin_login     = "example-admin"
  sql_aad_admin_object_id = "00000000-0000-0000-0000-000000000002"
}

run "default_web_starter" {
  command = plan

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.sql_database[0].enabled_metric).category == "Basic"
    error_message = "The managed SQL database diagnostic setting must export the Basic metric category."
  }

  assert {
    condition     = length(azurerm_linux_web_app.main.connection_string) == 0
    error_message = "The sample must start without an application SQL credential by default."
  }

  assert {
    condition     = contains(azurerm_key_vault_access_policy.deployer.secret_permissions, "Set") && toset(azurerm_key_vault_access_policy.app_service.secret_permissions) == toset(["Get", "List"])
    error_message = "The deploying principal needs its own secret-write policy."
  }

  assert {
    condition     = azurerm_service_plan.main.sku_name == "B1" && azurerm_mssql_database.main.sku_name == "S0" && azurerm_linux_web_app.main.https_only && azurerm_linux_web_app.main.site_config[0].application_stack[0].dotnet_version == "10.0"
    error_message = "The default starter must keep B1, S0, and HTTPS-only."
  }

  assert {
    condition     = length(azurerm_linux_web_app_slot.staging) == 0 && length(azurerm_application_insights.main) == 1
    error_message = "The staging slot must be opt-in; monitoring is on by default."
  }
}

run "staging_without_monitoring" {
  command = plan

  variables {
    app_service_sku     = "S1"
    enable_staging_slot = true
    enable_monitoring   = false
  }

  assert {
    condition     = length(azurerm_linux_web_app_slot.staging) == 1 && azurerm_linux_web_app_slot.staging[0].https_only && azurerm_linux_web_app_slot.staging[0].site_config[0].application_stack[0].dotnet_version == "10.0"
    error_message = "The opt-in staging slot must be HTTPS-only."
  }

  assert {
    condition     = length(azurerm_application_insights.main) == 0 && length(azurerm_log_analytics_workspace.main) == 0 && length(azurerm_monitor_diagnostic_setting.app_service) == 0 && length(azurerm_monitor_diagnostic_setting.sql_database) == 0
    error_message = "Disabling monitoring must omit all four monitoring resources."
  }

  assert {
    condition     = !contains(keys(azurerm_linux_web_app.main.app_settings), "APPINSIGHTS_INSTRUMENTATIONKEY") && !contains(keys(azurerm_linux_web_app_slot.staging[0].app_settings), "APPLICATIONINSIGHTS_CONNECTION_STRING")
    error_message = "Neither site nor slot should refer to disabled Application Insights."
  }
}

run "application_sql_references" {
  command = plan

  variables {
    app_service_sku           = "S1"
    enable_staging_slot       = true
    production_sql_secret_uri = "https://production-example.vault.azure.net/secrets/application-sql"
    staging_sql_secret_uri    = "https://staging-example.vault.azure.net/secrets/application-sql"
  }

  assert {
    condition = (
      one(azurerm_linux_web_app.main.connection_string).name == "DefaultConnection" &&
      one(azurerm_linux_web_app.main.connection_string).type == "SQLAzure" &&
      one(azurerm_linux_web_app.main.connection_string).value == "@Microsoft.KeyVault(SecretUri=${var.production_sql_secret_uri})" &&
      one(azurerm_linux_web_app_slot.staging[0].connection_string).name == "DefaultConnection" &&
      one(azurerm_linux_web_app_slot.staging[0].connection_string).type == "SQLAzure" &&
      one(azurerm_linux_web_app_slot.staging[0].connection_string).value == "@Microsoft.KeyVault(SecretUri=${var.staging_sql_secret_uri})" &&
      contains(azurerm_linux_web_app.main.sticky_settings[0].connection_string_names, "DefaultConnection")
    )
    error_message = "Each slot must use its own Key Vault reference and keep DefaultConnection bound to the slot."
  }
}
