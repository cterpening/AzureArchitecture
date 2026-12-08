data "azurerm_subscription" "current" {}

# Lighthouse delegation grants a managing tenant (MSP/CSP) access
# to this customer subscription with scoped RBAC roles.
resource "azurerm_lighthouse_definition" "msp_access" {
  name               = "MSP Access — ${var.workload}-${var.environment}"
  description        = "Delegated access for MSP to manage workload in ${var.environment} environment."
  managing_tenant_id = var.managing_tenant_id
  scope              = data.azurerm_subscription.current.id

  authorization {
    principal_id           = var.managing_principal_id
    role_definition_id     = "acdd72a7-3385-48ef-bd42-f606fba81ae7" # Reader
    principal_display_name = "MSP Read-Only Team"
  }

  authorization {
    principal_id           = var.managing_principal_id
    role_definition_id     = "b24988ac-6180-42a0-ab88-20f7382dd24c" # Contributor
    principal_display_name = "MSP Operations Team"
  }
}

resource "azurerm_lighthouse_assignment" "msp_access" {
  name                     = uuidv5("url", "${data.azurerm_subscription.current.id}/lh-assignment-${var.workload}-${var.environment}")
  scope                    = data.azurerm_subscription.current.id
  lighthouse_definition_id = azurerm_lighthouse_definition.msp_access.id
}
