variable "enable_capacity_reports" {
  type        = bool
  description = "Create a private container for performance-model run reports."
  default     = false
}

resource "azurerm_storage_container" "capacity_reports" {
  count                 = var.enable_capacity_reports ? 1 : 0
  name                  = "capacity-reports"
  storage_account_id    = azurerm_storage_account.main.id
  container_access_type = "private"
  metadata = {
    profile = jsondecode(file("${path.module}/capacity-profile.json")).profile
  }
}
