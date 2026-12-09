data "azurerm_subscription" "current" {}

module "identity_main" {
  source  = "Azure/avm-res-managedidentity-userassignedidentity/azurerm"
  version = "0.6.0"

  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
  enable_telemetry    = var.enable_avm_telemetry
}

# Federated identity credential linking the AKS service account to the managed identity
resource "azurerm_federated_identity_credential" "aks" {
  name                = "fed-aks-${var.service_account_namespace}-${var.service_account_name}"
  resource_group_name = azurerm_resource_group.main.name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = var.aks_oidc_issuer_url
  parent_id           = module.identity_main.resource_id
  subject             = "system:serviceaccount:${var.service_account_namespace}:${var.service_account_name}"
}

# Grant the identity Storage Blob Data Reader on the subscription (example downstream access)
resource "azurerm_role_assignment" "storage_reader" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.identity_main.principal_id
}
