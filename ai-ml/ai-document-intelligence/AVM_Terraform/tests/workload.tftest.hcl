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
  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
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
mock_provider "time" {}

variables {
  project_name    = "avmtest"
  resource_suffix = "avm01"
}

run "object_matcher" {
  command = plan
  variables {
    object_ocr = { document_reader_id = "00000000-0000-0000-0000-000000000014" }
  }
  assert {
    condition = (azurerm_linux_function_app.objects[0].https_only &&
      azurerm_linux_function_app.objects[0].site_config[0].application_stack[0].python_version == "3.12" &&
      azurerm_linux_function_app.objects[0].site_config[0].minimum_tls_version == "1.2" &&
      azurerm_role_assignment.object_document_reader[0].role_definition_name == "Cognitive Services User" &&
    azurerm_role_assignment.object_document_reader[0].principal_id == var.object_ocr.document_reader_id)
    error_message = "The Power Automate identity needs Read API access and a dedicated TLS matcher host."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.cognitive_docintel.resource.kind == "FormRecognizer" && module.cognitive_docintel.resource.sku_name == var.docintel_sku
    error_message = "The cognitive_docintel module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.cognitive_docintel.resource.kind == "FormRecognizer" && module.cognitive_docintel.resource.sku_name == var.docintel_sku
    error_message = "The cognitive_docintel module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
