variable "governance_visualizer" {
  description = "Private GitHub owner/repository and existing identity resource group in the provider subscription. Set to null to omit the scheduled report identity."
  type = object({
    repository          = string
    resource_group_name = string
  })
  default = null
  validation {
    condition     = var.governance_visualizer == null ? true : can(regex("^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$", var.governance_visualizer.repository))
    error_message = "Use the exact GitHub owner/repository name."
  }
}

resource "azurerm_user_assigned_identity" "visualizer" {
  count               = var.governance_visualizer == null ? 0 : 1
  name                = "id-${local.workloads_mg_name}-govviz"
  resource_group_name = var.governance_visualizer.resource_group_name
  location            = var.location
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "visualizer" {
  count               = length(azurerm_user_assigned_identity.visualizer)
  name                = "github-governance-report"
  resource_group_name = var.governance_visualizer.resource_group_name
  parent_id           = azurerm_user_assigned_identity.visualizer[0].id
  issuer              = "https://token.actions.githubusercontent.com"
  audience            = ["api://AzureADTokenExchange"]
  subject             = "repo:${var.governance_visualizer.repository}:environment:governance-report"
}

resource "azurerm_role_assignment" "visualizer" {
  count                            = length(azurerm_user_assigned_identity.visualizer)
  scope                            = azurerm_management_group.workloads.id
  role_definition_name             = "Reader"
  principal_id                     = azurerm_user_assigned_identity.visualizer[0].principal_id
  skip_service_principal_aad_check = true
}

output "visualizer_client_id" {
  description = "Client ID for the governance-report environment."
  value       = one(azurerm_user_assigned_identity.visualizer[*].client_id)
}
