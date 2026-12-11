variable "enable_mainframe_batch" {
  description = "Attach a worker identity and private input/control containers for the fixed-record reconciliation job."
  type        = bool
  default     = false
}

resource "azurerm_user_assigned_identity" "ledger" {
  count               = var.enable_mainframe_batch ? 1 : 0
  name                = "id-ledger-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags

  lifecycle {
    precondition {
      condition     = var.batch_pool_os_type == "linux"
      error_message = "The fixed-record worker requires a Linux Batch pool prepared with Python."
    }
  }
}

resource "azurerm_storage_container" "ledger" {
  for_each              = var.enable_mainframe_batch ? toset(["ledger-input", "ledger-control"]) : toset([])
  name                  = each.key
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "ledger" {
  for_each             = azurerm_storage_container.ledger
  scope                = each.value.id
  role_definition_name = each.key == "ledger-input" ? "Storage Blob Data Reader" : "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.ledger[0].principal_id
  principal_type       = "ServicePrincipal"
}

output "mainframe_batch" {
  value = !var.enable_mainframe_batch ? null : {
    pool        = azurerm_batch_pool.main.name
    identity_id = azurerm_user_assigned_identity.ledger[0].id
    client_id   = azurerm_user_assigned_identity.ledger[0].client_id
    input_url   = "${azurerm_storage_account.main.primary_blob_endpoint}ledger-input"
    control_url = "${azurerm_storage_account.main.primary_blob_endpoint}ledger-control"
  }
}
