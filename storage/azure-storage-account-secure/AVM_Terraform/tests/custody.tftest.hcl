mock_provider "random" {}
mock_provider "time" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}

run "default_has_no_evidence_container" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.custody) == 0
    error_message = "The baseline must leave evidence collection disabled."
  }
}

run "time_bound_evidence_container" {
  command = plan
  variables {
    custody = {
      retention_days      = 90
      writer_principal_id = "11111111-1111-1111-1111-111111111111"
      reader_principal_id = "22222222-2222-2222-2222-222222222222"
    }
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.custody) == 1 &&
      jsondecode(azurerm_resource_group_template_deployment.custody[0].template_content).resources[1].properties.allowProtectedAppendWrites == false
    )
    error_message = "The evidence deployment must disallow changes to existing receipt blobs."
  }
}
