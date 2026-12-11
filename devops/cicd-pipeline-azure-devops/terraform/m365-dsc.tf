variable "m365_certificate_reader" {
  description = "Federated Azure DevOps service connection principal and existing Key Vault secret for this tenant's deployment certificate."
  type        = object({ principal_id = string, secret_name = string })
  default     = null
  validation {
    condition = var.m365_certificate_reader == null ? true : (
      can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.m365_certificate_reader.principal_id)) &&
      can(regex("^[a-zA-Z0-9-]{1,127}$", var.m365_certificate_reader.secret_name))
    )
    error_message = "Use the service principal object ID and a valid Key Vault secret name."
  }
}
resource "azurerm_role_assignment" "m365_certificate_reader" {
  count                = var.m365_certificate_reader == null ? 0 : 1
  scope                = "${azurerm_resource_group.main.id}/providers/Microsoft.KeyVault/vaults/${local.key_vault_name}/secrets/${var.m365_certificate_reader.secret_name}"
  role_definition_name = "Key Vault Secrets User"
  principal_id         = var.m365_certificate_reader.principal_id
  principal_type       = "ServicePrincipal"
  depends_on           = [azurerm_key_vault.main]
  lifecycle {
    precondition {
      condition     = var.enable_key_vault
      error_message = "The tenant configuration pipeline needs its environment's Key Vault."
    }
  }
}
