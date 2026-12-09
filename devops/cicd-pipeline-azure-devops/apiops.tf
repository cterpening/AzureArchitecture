variable "apiops_access" {
  description = "Optional APIOps access to an existing APIM service in this starter's resource group. Use a separate service and federated service principal in each environment."
  type = object({
    service_name = string
    principal_id = string
    mode         = string
  })
  default = null
  validation {
    condition = var.apiops_access == null ? true : (
      contains(["extract", "publish"], var.apiops_access.mode) &&
      can(regex("^[A-Za-z0-9][A-Za-z0-9-]{0,48}[A-Za-z0-9]$", var.apiops_access.service_name)) &&
      can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", var.apiops_access.principal_id))
    )
    error_message = "Supply a valid APIM name, principal object ID and extract or publish mode."
  }
}

locals {
  apiops_write      = var.apiops_access == null ? false : var.apiops_access.mode == "publish"
  apiops_service_id = var.apiops_access == null ? null : "${azurerm_resource_group.main.id}/providers/Microsoft.ApiManagement/service/${var.apiops_access.service_name}"
}

resource "azurerm_role_assignment" "apiops_reader" {
  count                = var.apiops_access == null ? 0 : 1
  scope                = local.apiops_service_id
  role_definition_name = "Reader"
  principal_id         = var.apiops_access.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_definition" "apiops_publisher" {
  count       = local.apiops_write ? 1 : 0
  name        = "APIOps API publisher - ${var.apiops_access.service_name}"
  scope       = azurerm_resource_group.main.id
  description = "Import API specifications and update API policies. Pair with Reader on the individual APIM service."
  permissions {
    actions = [
      "Microsoft.ApiManagement/service/apis/write",
      "Microsoft.ApiManagement/service/apis/operations/write",
      "Microsoft.ApiManagement/service/apis/policies/write",
    ]
  }
  assignable_scopes = [azurerm_resource_group.main.id]
}

resource "azurerm_role_assignment" "apiops_publisher" {
  count              = local.apiops_write ? 1 : 0
  scope              = local.apiops_service_id
  role_definition_id = azurerm_role_definition.apiops_publisher[0].role_definition_resource_id
  principal_id       = var.apiops_access.principal_id
  principal_type     = "ServicePrincipal"
}

# APIOps CLI 1.0.5 checks the target group before it reads the service.
resource "azurerm_role_definition" "apiops_group_lookup" {
  count = local.apiops_write ? 1 : 0
  name  = "APIOps group lookup - ${var.apiops_access.service_name}"
  scope = azurerm_resource_group.main.id
  permissions {
    actions = ["Microsoft.Resources/subscriptions/resourceGroups/read"]
  }
  assignable_scopes = [azurerm_resource_group.main.id]
}

resource "azurerm_role_assignment" "apiops_group_lookup" {
  count              = local.apiops_write ? 1 : 0
  scope              = azurerm_resource_group.main.id
  role_definition_id = azurerm_role_definition.apiops_group_lookup[0].role_definition_resource_id
  principal_id       = var.apiops_access.principal_id
  principal_type     = "ServicePrincipal"
}
