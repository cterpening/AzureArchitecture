mock_provider "azurerm" {}

variables {
  sql_admin_password = "Only-A-Local-Fixture-9"
}

run "baseline_is_opt_in" {
  command = plan

  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.finance_baseline) == 0 &&
      length(azurerm_role_assignment.finance_raw_writer) == 0 &&
      length(azurerm_role_assignment.finance_curated_reader) == 0
    )
    error_message = "Finance resources require a configured source and serving database."
  }
}

run "deploy_finance_pipeline" {
  command = plan
  variables {
    finance_baseline = {
      sourceServer          = "ledger.internal.example"
      sourceDatabase        = "Finance"
      sourceUsername        = "finance_ingest"
      sourcePasswordSecret  = "finance-source-password"
      keyVaultUrl           = "https://finance-kv.vault.azure.net/"
      databricksUrl         = "https://adb-987654321.4.azuredatabricks.net"
      databricksWorkspaceId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-analytics/providers/Microsoft.Databricks/workspaces/finance"
      databricksClusterId   = "1234-567890-example"
      notebookPath          = "/Shared/finance/finance"
      servingServer         = "finance.database.windows.net"
      servingDatabase       = "Reporting"
    }
  }

  assert {
    condition = (
      azurerm_resource_group_template_deployment.finance_baseline[0].deployment_mode == "Incremental" &&
      jsondecode(azurerm_resource_group_template_deployment.finance_baseline[0].parameters_content).config.value == var.finance_baseline &&
      one([for r in jsondecode(azurerm_resource_group_template_deployment.finance_baseline[0].template_content).resources : r.properties.type if endswith(r.type, "/integrationRuntimes")]) == "SelfHosted" &&
      azurerm_role_assignment.finance_raw_writer[0].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.finance_curated_reader[0].role_definition_name == "Storage Blob Data Reader"
    )
    error_message = "The baseline needs the source runtime, configured factory assets and container-level access."
  }
}
