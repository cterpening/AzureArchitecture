resource "azurerm_user_assigned_identity" "probe" {
  name                = "${var.name}-read-probe"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

locals {
  blob_account_ids = { for key, r in var.topology.regions : key => "${azurerm_resource_group.main.id}/providers/Microsoft.Storage/storageAccounts/${r.storageAccount}" }
}

resource "azurerm_role_assignment" "probe" {
  for_each             = local.blob_account_ids
  scope                = each.value
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azurerm_user_assigned_identity.probe.principal_id
  principal_type       = "ServicePrincipal"
  depends_on           = [azurerm_resource_group_template_deployment.region]
}

resource "azurerm_monitor_diagnostic_setting" "blob_reads" {
  for_each                       = local.blob_account_ids
  name                           = "private-blob-reads"
  target_resource_id             = "${each.value}/blobServices/default"
  log_analytics_workspace_id     = "${azurerm_resource_group.main.id}/providers/Microsoft.OperationalInsights/workspaces/${var.name}-${each.key}-logs"
  log_analytics_destination_type = "Dedicated"
  enabled_log {
    category = "StorageRead"
  }
  depends_on = [azurerm_resource_group_template_deployment.region]
}

output "probe_client_id" {
  value = azurerm_user_assigned_identity.probe.client_id
}
