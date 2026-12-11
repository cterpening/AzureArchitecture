variable "independent_copy" {
  description = "Regional staging VM protection. The regional guard is owned by the security team in a separate subscription."
  type = object({
    guard_id        = string
    operator_group  = string
    lock_after_test = optional(bool, false)
  })
  default = null
  validation {
    condition = var.independent_copy == null ? true : (
      can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft.DataProtection/resourceGuards/[^/]+$", var.independent_copy.guard_id)) &&
      can(regex("^[0-9a-fA-F-]{36}$", var.independent_copy.operator_group)) &&
      length(var.vm_ids) == 1 && var.enable_monitoring && var.retention_daily_count >= 14
    )
    error_message = "Use a Resource Guard ID, a vault operator group, one regional staging VM, monitoring and at least 14 daily recovery points."
  }
}

resource "azurerm_recovery_services_vault_resource_guard_association" "copy" {
  count             = var.independent_copy == null ? 0 : 1
  vault_id          = azurerm_recovery_services_vault.main.id
  resource_guard_id = var.independent_copy.guard_id
}

resource "azurerm_role_assignment" "copy_operator" {
  count                = var.independent_copy == null ? 0 : 1
  scope                = azurerm_recovery_services_vault.main.id
  role_definition_name = "Backup Operator"
  principal_id         = var.independent_copy.operator_group
  principal_type       = "Group"
}
