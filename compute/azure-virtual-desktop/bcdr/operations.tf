variable "log_analytics_workspace_id" {
  type        = string
  description = "Existing central workspace for AVD broker health and cutover evidence."
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  tags = merge({
    Environment        = "Pilot"
    Workload           = "AzureVirtualDesktop"
    ManagedBy          = "Terraform"
    Owner              = "DesktopOperations"
    CostCenter         = "IT"
    DataClassification = "Confidential"
  }, var.tags)
}
resource "azurerm_user_assigned_identity" "observer" {
  for_each            = var.regions
  name                = "id-avd-observer-${each.key}"
  location            = each.value.location
  resource_group_name = each.value.resourceGroup
  tags                = local.tags
}
resource "azurerm_role_assignment" "observe_pool" {
  for_each             = var.regions
  scope                = azurerm_virtual_desktop_host_pool.regional[each.key].id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.observer[each.key].principal_id
  principal_type       = "ServicePrincipal"
}
resource "azurerm_monitor_diagnostic_setting" "broker" {
  for_each                   = var.regions
  name                       = "broker-health"
  target_resource_id         = azurerm_virtual_desktop_host_pool.regional[each.key].id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  dynamic "enabled_log" {
    for_each = toset(["Connection", "Checkpoint", "Management", "Error"])
    content { category = enabled_log.value }
  }
}
