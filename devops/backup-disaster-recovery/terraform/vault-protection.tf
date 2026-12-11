# AzureRM 5 leaves soft delete to Azure Backup. Read the service's effective setting.
data "azapi_resource" "backup_config" {
  for_each = {
    primary = azurerm_recovery_services_vault.primary.id
    dr      = azurerm_recovery_services_vault.dr.id
  }

  type                   = "Microsoft.RecoveryServices/vaults/backupconfig@2024-04-01"
  name                   = "vaultconfig"
  parent_id              = each.value
  response_export_values = ["properties.softDeleteFeatureState"]

  # The backup configuration can briefly trail a newly created vault.
  retry = {
    error_message_regex  = ["(?i)(404|not[ _-]?found)"]
    interval_seconds     = 5
    max_interval_seconds = 20
  }
  timeouts { read = "3m" }

  lifecycle {
    postcondition {
      condition     = try(contains(["enabled", "alwayson"], lower(self.output.properties.softDeleteFeatureState)), false)
      error_message = "Azure Backup must report Enabled or AlwaysON for the vault at ${self.parent_id}. Check the vault backup configuration before continuing."
    }
  }
}
