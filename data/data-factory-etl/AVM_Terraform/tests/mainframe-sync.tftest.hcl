mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}
variables {
  project_name       = "avmtest"
  sql_admin_password = "Fixture-Only123!"
}

run "existing_factory" {
  command = plan
  assert {
    condition     = length(azurerm_data_factory_integration_runtime_self_hosted.mainframe) == 0 && length(azurerm_data_factory_pipeline.mainframe_sync) == 0
    error_message = "The customer sync profile must require explicit opt-in."
  }
}

run "scoped_customer_sync" {
  command = plan
  variables {
    mainframe_sync = {
      server                  = "source.example.org:5046", database = "APP", username = "ADFSYNC",
      certificate_common_name = "source.example.org", password_secret = "db2-reader"
    }
  }
  assert {
    condition = (
      azurerm_data_factory_linked_custom_service.db2[0].type == "Db2" &&
      one(azurerm_data_factory_linked_custom_service.db2[0].integration_runtime).name == "MainframeRuntime" &&
      azurerm_data_factory_custom_dataset.sync_journal[0].type == "Db2Table" &&
      azurerm_data_factory_custom_dataset.sync_stage[0].type == "AzureSqlTable" &&
      azurerm_data_factory_pipeline.mainframe_sync[0].concurrency == 1 &&
      jsondecode(azurerm_data_factory_pipeline.mainframe_sync[0].activities_json)[3].typeProperties.storedProcedureName == "dbo.MfApply"
    )
    error_message = "Route the committed Db2 journal via the self-hosted runtime and stage it before checkpoint advancement."
  }
}
