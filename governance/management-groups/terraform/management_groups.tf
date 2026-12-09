# Azure Management Groups — CAF enterprise hierarchy
# Management groups are tenant-scoped (no resource group required)

resource "azurerm_management_group" "platform" {
  name                       = local.platform_mg_name
  display_name               = "Platform"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_management_group_id}"
}

resource "azurerm_management_group" "workloads" {
  name                       = local.workloads_mg_name
  display_name               = "Workloads"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_management_group_id}"
}

resource "azurerm_management_group" "sandbox" {
  name                       = local.sandbox_mg_name
  display_name               = "Sandbox"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_management_group_id}"
}

resource "azurerm_management_group" "decommissioned" {
  name                       = local.decommissioned_name
  display_name               = "Decommissioned"
  parent_management_group_id = "/providers/Microsoft.Management/managementGroups/${var.root_management_group_id}"
}
