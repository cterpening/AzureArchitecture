variable "tag_inheritance" {
  description = "Opt into missing-tag inheritance in one existing resource group. Supplying a target starts in audit mode."
  type = object({
    resource_group_name = string
    tag_name            = string
    mode                = optional(string, "audit")
  })
  default = null
  validation {
    condition = var.tag_inheritance == null ? true : (
      can(regex("^[^/]{1,90}$", var.tag_inheritance.resource_group_name)) &&
      try(trimspace(var.tag_inheritance.resource_group_name) != "", false) &&
      can(regex("^[^<>%&\\\\?/'\\[\\]]{1,512}$", var.tag_inheritance.tag_name)) &&
      try(trimspace(var.tag_inheritance.tag_name) != "", false) &&
      contains(["audit", "enforce"], var.tag_inheritance.mode)
    )
    error_message = "Provide one resource group name, one nonblank tag name and audit or enforce mode."
  }
}

locals {
  enforce_tag_inheritance = try(var.tag_inheritance.mode == "enforce", false)
}

data "azurerm_resource_group" "tag_target" {
  count = var.tag_inheritance == null ? 0 : 1
  name  = var.tag_inheritance.resource_group_name
}

resource "azurerm_resource_group_policy_assignment" "tag_inheritance" {
  count                = var.tag_inheritance == null ? 0 : 1
  name                 = "caf-inherit-tag"
  display_name         = "Inherit a missing resource group tag"
  resource_group_id    = data.azurerm_resource_group.tag_target[0].id
  location             = data.azurerm_resource_group.tag_target[0].location
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/ea3f2387-9b95-492a-a190-fcdc54f7b070"
  parameters           = jsonencode({ tagName = { value = var.tag_inheritance.tag_name } })
  enforce              = local.enforce_tag_inheritance
  identity {
    type = "SystemAssigned"
  }
}

data "azurerm_subscription" "tag_target" {
  count = local.enforce_tag_inheritance ? 1 : 0
}

resource "azurerm_role_assignment" "tag_contributor" {
  count              = local.enforce_tag_inheritance ? 1 : 0
  scope              = data.azurerm_resource_group.tag_target[0].id
  role_definition_id = "${data.azurerm_subscription.tag_target[0].id}/providers/Microsoft.Authorization/roleDefinitions/4a9ae827-6dc8-4573-8ac7-8239d42aa03f"
  principal_id       = azurerm_resource_group_policy_assignment.tag_inheritance[0].identity[0].principal_id
  principal_type     = "ServicePrincipal"
}
