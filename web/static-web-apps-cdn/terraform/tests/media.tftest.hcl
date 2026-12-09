mock_provider "azurerm" {}
mock_provider "random" {}

variables { project_name = "webtest" }

run "public_media_origin" {
  command = plan
  assert {
    condition = (
      azurerm_storage_account.assets.allow_nested_items_to_be_public &&
      azurerm_storage_container.media.container_access_type == "blob" &&
      azurerm_storage_account_static_website.assets.index_document == "index.html" &&
      length(azurerm_monitor_diagnostic_setting.cdn_diag) == 1
    )
    error_message = "The CDN needs anonymous reads for media, the existing website index and profile diagnostics."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      length(azurerm_monitor_diagnostic_setting.cdn_diag) == 0 &&
      length(azurerm_monitor_diagnostic_setting.storage_diag) == 0
    )
    error_message = "Disabling monitoring should skip the workspace and both diagnostic settings."
  }
}
