variable "enable_order_forecast" {
  type        = bool
  default     = false
  description = "Create two identity-based datastores for the per-store/SKU training and batch scoring jobs."
}

variable "enable_video_analysis" {
  type        = bool
  default     = false
  description = "Create private ADLS datastores for video input and timestamped model predictions."
}

locals {
  job_store_roles = merge(var.enable_order_forecast ? {
    ordersource  = "Storage Blob Data Reader"
    orderresults = "Storage Blob Data Contributor"
    } : {}, var.enable_video_analysis ? {
    videosource  = "Storage Blob Data Reader"
    videoresults = "Storage Blob Data Contributor"
  } : {})
}

resource "azurerm_storage_container" "forecast" {
  for_each              = local.job_store_roles
  name                  = each.key
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_machine_learning_datastore_datalake_gen2" "forecast" {
  for_each             = local.job_store_roles
  name                 = each.key
  workspace_id         = module.ml_main.resource_id
  storage_container_id = azurerm_storage_container.forecast[each.key].resource_manager_id
}

resource "azurerm_role_assignment" "forecast_compute" {
  for_each             = local.job_store_roles
  scope                = azurerm_storage_container.forecast[each.key].resource_manager_id
  principal_id         = azurerm_machine_learning_compute_cluster.batch.identity[0].principal_id
  role_definition_name = each.value
  principal_type       = "ServicePrincipal"
}
