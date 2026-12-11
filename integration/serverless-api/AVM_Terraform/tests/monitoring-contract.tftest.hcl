mock_provider "azapi" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}

variables {
  apim_publisher_email = "audit@example.org"
  apim_publisher_name  = "Audit"
}

run "browser_session" {
  command = plan
  variables {
    spa_bff = {
      tenant_id          = "00000000-0000-0000-0000-000000000001"
      client_id          = "00000000-0000-0000-0000-000000000002"
      scope              = "api://demo/profile.read"
      public_origin      = "https://gateway.example.org"
      upstream_url       = "https://backend.example.org/v1/profile"
      vault_id           = "/subscriptions/00000000-0000-0000-0000-000000000003/resourceGroups/demo/providers/Microsoft.KeyVault/vaults/browser"
      vault_url          = "https://browser.vault.azure.net/"
      client_secret_name = "client-secret"
      cookie_key_name    = "cookie-key"
    }
  }
  assert {
    condition = (azurerm_api_management_api.bff[0].path == "bff" &&
      !azurerm_api_management_api.bff[0].subscription_required &&
      length(azurerm_api_management_api_operation_policy.bff) == 6 &&
      azurerm_api_management_named_value.bff_secret["bff-cookie-key"].secret &&
      azurerm_api_management_named_value.bff_secret["bff-client-secret"].value_from_key_vault[0].secret_id == "https://browser.vault.azure.net/secrets/client-secret" &&
    azurerm_role_assignment.bff_secret[0].scope == var.spa_bff.vault_id)
    error_message = "The BFF requires all six HTTPS operations and Key Vault-backed credentials."
  }
}

run "default_flex_api" {
  command = plan

  assert {
    condition = (
      azurerm_service_plan.flex.os_type == "Linux" &&
      azurerm_service_plan.flex.sku_name == "FC1" &&
      azurerm_function_app_flex_consumption.main.runtime_name == "dotnet-isolated" &&
      azurerm_function_app_flex_consumption.main.runtime_version == "11.0" &&
      azurerm_function_app_flex_consumption.main.instance_memory_in_mb == 2048 &&
      azurerm_function_app_flex_consumption.main.maximum_instance_count == 100 &&
      length(azurerm_function_app_flex_consumption.main.always_ready) == 0
    )
    error_message = "The default must be a scale-to-zero .NET 11 isolated Linux Flex app with 2 GiB and a 100-instance maximum."
  }

  assert {
    condition = (
      azurerm_function_app_flex_consumption.main.https_only &&
      one(azurerm_function_app_flex_consumption.main.identity).type == "SystemAssigned" &&
      azurerm_function_app_flex_consumption.main.storage_authentication_type == "SystemAssignedIdentity" &&
      azurerm_function_app_flex_consumption.main.storage_container_type == "blobContainer" &&
      azurerm_storage_container.deployments.container_access_type == "private" &&
      azurerm_role_assignment.function_storage.role_definition_name == "Storage Blob Data Owner" &&
      azurerm_function_app_flex_consumption.main.app_settings["AzureWebJobsStorage"] == "" &&
      contains(keys(azurerm_function_app_flex_consumption.main.app_settings), "AzureWebJobsStorage__accountName") &&
      length(setintersection(keys(azurerm_function_app_flex_consumption.main.app_settings), ["WEBSITE_RUN_FROM_PACKAGE", "FUNCTIONS_EXTENSION_VERSION", "FUNCTIONS_WORKER_RUNTIME"])) == 0
    )
    error_message = "The Flex host and its private deployment container must use the app identity without legacy runtime or package settings."
  }

  assert {
    condition = (
      azurerm_api_management_api.main[0].subscription_required &&
      one(jsondecode(azurerm_resource_group_template_deployment.gateway_key[0].template_content).resources).properties.secret &&
      one(jsondecode(azurerm_resource_group_template_deployment.gateway_key[0].template_content).resources).properties.value == "[listKeys(concat(parameters('functionAppId'), '/host/default'), '2024-11-01').functionKeys.default]" &&
      !contains(keys(jsondecode(azurerm_resource_group_template_deployment.gateway_key[0].template_content)), "outputs") &&
      azurerm_api_management_backend.main[0].credentials[0].header["x-functions-key"] == "{{function-key}}" &&
      toset([for op in azurerm_api_management_api_operation.http : "${op.method} ${op.url_template}"]) == toset([
        "GET /items", "POST /items", "GET /items/{id}", "PUT /items/{id}", "DELETE /items/{id}", "GET /health"
      ]) &&
      alltrue([for op in azurerm_api_management_api_operation.http :
        endswith(op.url_template, "/{id}") ? one(op.template_parameter).name == "id" && one(op.template_parameter).required : length(op.template_parameter) == 0
      ]) &&
      strcontains(azurerm_api_management_api_policy.main[0].xml_content, "<origin>*</origin>")
    )
    error_message = "APIM must route all six sample endpoints, declare path parameters, use a secret backend key and render its CORS origins."
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      length(azurerm_application_insights.main) == 1 &&
      length(azurerm_api_management_logger.main) == 1 &&
      length(azurerm_monitor_diagnostic_setting.function_app) == 1 &&
      length(azurerm_monitor_diagnostic_setting.apim) == 1 &&
      length(azurerm_consumption_budget_resource_group.main) == 1 &&
      length(azurerm_cosmosdb_account.main) == 0
    )
    error_message = "Telemetry and the budget must be present by default, with Cosmos DB opt-in."
  }
}

run "without_monitoring_with_cosmos_and_always_ready_http" {
  command = plan

  variables {
    enable_monitoring      = false
    enable_cosmos_db       = true
    dotnet_version         = "10.0"
    function_app_always_on = true
    cors_allowed_origins   = []
  }

  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_application_insights.main) == 0 &&
      length(azurerm_api_management_logger.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.function_app) == 0 &&
      length(azurerm_monitor_diagnostic_setting.apim) == 0 &&
      length(azurerm_consumption_budget_resource_group.main) == 0 &&
      azurerm_function_app_flex_consumption.main.site_config[0].application_insights_connection_string == null
    )
    error_message = "Disabling monitoring must remove the telemetry, budget and Functions instrumentation."
  }

  assert {
    condition = (
      azurerm_function_app_flex_consumption.main.runtime_version == "10.0" &&
      one(azurerm_function_app_flex_consumption.main.always_ready).name == "http" &&
      one(azurerm_function_app_flex_consumption.main.always_ready).instance_count == 1 &&
      length(azurerm_function_app_flex_consumption.main.site_config[0].cors) == 0 &&
      !strcontains(azurerm_api_management_api_policy.main[0].xml_content, "<cors") &&
      length(azurerm_cosmosdb_account.main) == 1 &&
      azurerm_cosmosdb_sql_container.main[0].partition_key_paths[0] == "/id" &&
      azurerm_function_app_flex_consumption.main.app_settings["CosmosDbDatabaseName"] == azurerm_cosmosdb_sql_database.main[0].name &&
      azurerm_function_app_flex_consumption.main.app_settings["CosmosDbContainerName"] == azurerm_cosmosdb_sql_container.main[0].name
    )
    error_message = "Runtime overrides, HTTP always-ready, CORS opt-out and optional Cosmos resources must be wired independently."
  }
}

run "publish_host_before_configuring_gateway" {
  command = plan

  variables {
    configure_api_backend = false
  }

  assert {
    condition = (
      azurerm_service_plan.flex.sku_name == "FC1" &&
      azurerm_function_app_flex_consumption.main.runtime_version == "11.0" &&
      azurerm_role_assignment.function_storage.role_definition_name == "Storage Blob Data Owner" &&
      length(azurerm_resource_group_template_deployment.gateway_key) == 0 &&
      length(azurerm_api_management_api.main) == 0 &&
      length(azurerm_api_management_api_operation.http) == 0 &&
      length(azurerm_api_management_backend.main) == 0 &&
      length(azurerm_api_management_api_policy.main) == 0 &&
      output.api_base_url == null
    )
    error_message = "Staging must provision the Flex app and its storage access while deferring host-key retrieval and every gateway route."
  }
}

run "classic_plan_requires_migration" {
  command = plan

  variables {
    function_app_plan_sku = "Y1"
  }

  expect_failures = [var.function_app_plan_sku]
}
