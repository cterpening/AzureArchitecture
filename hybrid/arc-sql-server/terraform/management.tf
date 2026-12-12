variable "arc_sql_host" {
  description = "Approved existing Windows Arc machine. Omit extension to observe the automatically installed SQL agent and its current license settings."
  type = object({
    resource_group_name      = string
    machine_name             = string
    query_audit_workspace_id = optional(string)
    extension = optional(object({
      license_type       = string
      excluded_instances = optional(list(string), [])
    }))
  })
  default = null
  validation {
    condition     = try(var.arc_sql_host.extension, null) == null ? true : contains(["LicenseOnly", "Paid", "PAYG"], var.arc_sql_host.extension.license_type)
    error_message = "For a managed SQL extension, explicitly supply LicenseOnly, Paid, or PAYG according to entitlements."
  }
}

resource "azurerm_monitor_diagnostic_setting" "query_audit" {
  count                      = var.enable_monitoring && try(var.arc_sql_host.query_audit_workspace_id, null) != null ? 1 : 0
  name                       = "sql-management-query-audit"
  target_resource_id         = azurerm_log_analytics_workspace.this.id
  log_analytics_workspace_id = var.arc_sql_host.query_audit_workspace_id
  enabled_log { category = "Audit" }
}

data "azurerm_arc_machine" "sql" {
  count               = var.arc_sql_host == null ? 0 : 1
  name                = var.arc_sql_host.machine_name
  resource_group_name = var.arc_sql_host.resource_group_name
  lifecycle {
    postcondition {
      condition     = lower(self.os_type) == "windows"
      error_message = "This pilot targets an existing Windows SQL Server host."
    }
  }
}
resource "azurerm_arc_machine_extension" "sql" {
  count                     = try(var.arc_sql_host.extension, null) == null ? 0 : 1
  name                      = "WindowsAgent.SqlServer"
  arc_machine_id            = data.azurerm_arc_machine.sql[0].id
  location                  = data.azurerm_arc_machine.sql[0].location
  publisher                 = "Microsoft.AzureData"
  type                      = "WindowsAgent.SqlServer"
  type_handler_version      = "1.1"
  automatic_upgrade_enabled = true
  settings = jsonencode({
    SqlManagement        = { IsEnabled = true }
    LicenseType          = var.arc_sql_host.extension.license_type
    ExcludedSqlInstances = var.arc_sql_host.extension.excluded_instances
  })
}
resource "azurerm_policy_definition" "sql" {
  count        = var.arc_sql_host == null ? 0 : 1
  name         = "audit-arc-sql-${substr(sha256(lower(data.azurerm_arc_machine.sql[0].id)), 0, 16)}"
  display_name = "Audit the SQL Server extension on ${var.arc_sql_host.machine_name}"
  policy_type  = "Custom"
  mode         = "All"
  policy_rule  = file("${path.module}/../management/audit-extension.json")
}
resource "azurerm_resource_policy_assignment" "sql" {
  count                = var.arc_sql_host == null ? 0 : 1
  name                 = "arc-sql-health"
  display_name         = "Audit the Arc SQL extension"
  policy_definition_id = azurerm_policy_definition.sql[0].id
  resource_id          = data.azurerm_arc_machine.sql[0].id
}
