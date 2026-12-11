variable "refactor_oidc_issuer" {
  description = "Enable the pricing workload with the exact issuer URL of an existing workload-identity enabled AKS cluster."
  type        = string
  default     = null
  validation {
    condition     = var.refactor_oidc_issuer == null ? true : can(regex("^https://[^ /]+/[^ ]+$", var.refactor_oidc_issuer))
    error_message = "Provide the HTTPS AKS OIDC issuer URL."
  }
}

resource "azurerm_user_assigned_identity" "pricing" {
  count               = var.refactor_oidc_issuer == null ? 0 : 1
  name                = "${var.sql_server_name}-pricing"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  lifecycle {
    precondition {
      condition     = var.enable_private_endpoint && var.private_endpoint_subnet_id != null && var.vnet_id != null
      error_message = "The pricing workload requires a private SQL endpoint and linked DNS."
    }
  }
}

resource "azurerm_federated_identity_credential" "pricing" {
  count               = var.refactor_oidc_issuer == null ? 0 : 1
  name                = "pricing"
  issuer              = var.refactor_oidc_issuer
  audience            = ["api://AzureADTokenExchange"]
  subject             = "system:serviceaccount:refactor:pricing"
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.pricing[0].id
}

output "refactor_contract" {
  value = var.refactor_oidc_issuer == null ? null : {
    sqlHost     = nonsensitive(module.sql_main.resource.fully_qualified_domain_name)
    database    = azurerm_mssql_database.main.name
    clientId    = azurerm_user_assigned_identity.pricing[0].client_id
    principalId = azurerm_user_assigned_identity.pricing[0].principal_id
  }
}
