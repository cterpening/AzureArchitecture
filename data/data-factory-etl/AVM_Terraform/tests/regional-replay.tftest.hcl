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

variables {
  project_name       = "avmtest"
  sql_admin_password = "Local-Fixture-4!Only"
  resource_suffix    = "avm01"
}

run "replay_disabled" {
  command = plan
  assert {
    condition     = length(azurerm_resource_group_template_deployment.regional_replay) == 0
    error_message = "Enable regional replay explicitly."
  }
}

run "regional_replay" {
  command = plan
  variables {
    regional_replay = {
      recoveryFactoryName   = "adf-finance-recovery-test"
      recoveryLocation      = "westus2"
      recoveryResourceGroup = "rg-finance-recovery"
      sqlListener           = "finance-fg.database.windows.net"
      database              = "FinanceAudit"
      primaryRuntime        = "PrimarySqlRuntime"
      recoveryRuntime       = "RecoverySqlRuntime"
    }
  }
  assert {
    condition = (
      toset(keys(azurerm_resource_group_template_deployment.regional_replay)) == toset(["primary", "recovery"]) &&
      azurerm_resource_group_template_deployment.regional_replay["recovery"].resource_group_name == var.regional_replay.recoveryResourceGroup &&
      alltrue([for key, deployment in azurerm_resource_group_template_deployment.regional_replay :
        jsondecode(deployment.parameters_content).integrationRuntime.value == (key == "primary" ? var.regional_replay.primaryRuntime : var.regional_replay.recoveryRuntime) &&
        jsondecode(deployment.parameters_content).sqlListener.value == var.regional_replay.sqlListener &&
      jsondecode(deployment.template_content).resources[1].properties.activities[0].type == "Script"])
    )
    error_message = "Create identical replay pipelines and connect both runtimes to the shared read-write listener."
  }
}

run "reject_same_region" {
  command = plan
  variables {
    regional_replay = merge(jsondecode(file("../replay/config.example.json")), { recoveryLocation = "eastus2" })
  }
  expect_failures = [azurerm_resource_group_template_deployment.regional_replay]
}
