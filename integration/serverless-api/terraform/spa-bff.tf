variable "spa_bff" {
  description = "Optional same-origin Entra web-client, protected API URL and precreated RBAC Key Vault secrets for the APIM gateway."
  type = object({
    tenant_id          = string
    client_id          = string
    scope              = string
    public_origin      = string
    upstream_url       = string
    vault_id           = string
    vault_url          = string
    client_secret_name = string
    cookie_key_name    = string
  })
  default = null
  validation {
    condition = var.spa_bff == null ? true : (can(regex("^https://[A-Za-z0-9.-]+(:[0-9]+)?$", var.spa_bff.public_origin)) &&
    startswith(var.spa_bff.upstream_url, "https://") && var.spa_bff.client_secret_name != var.spa_bff.cookie_key_name)
    error_message = "Set an HTTPS origin, a fixed HTTPS backend and distinct credential and cookie-key secrets."
  }
}

locals {
  bff_values = var.spa_bff == null ? {} : {
    "bff-tenant"   = var.spa_bff.tenant_id
    "bff-client"   = var.spa_bff.client_id
    "bff-scope"    = var.spa_bff.scope
    "bff-origin"   = var.spa_bff.public_origin
    "bff-upstream" = var.spa_bff.upstream_url
  }
  bff_secrets = var.spa_bff == null ? {} : {
    "bff-client-secret" = var.spa_bff.client_secret_name
    "bff-cookie-key"    = var.spa_bff.cookie_key_name
  }
}

resource "azurerm_api_management_named_value" "bff" {
  for_each            = local.bff_values
  name                = each.key
  display_name        = each.key
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  value               = each.value
}

resource "azurerm_role_assignment" "bff_secret" {
  count                = var.spa_bff == null ? 0 : 1
  scope                = var.spa_bff.vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_api_management.main.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_api_management_named_value" "bff_secret" {
  for_each            = local.bff_secrets
  name                = each.key
  display_name        = each.key
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  secret              = true
  value_from_key_vault { secret_id = "${trimsuffix(var.spa_bff.vault_url, "/")}/secrets/${each.value}" }
  depends_on = [azurerm_role_assignment.bff_secret]
}

resource "azurerm_api_management_api" "bff" {
  count                 = var.spa_bff == null ? 0 : 1
  name                  = "spa-bff"
  display_name          = "Browser session"
  api_management_name   = azurerm_api_management.main.name
  resource_group_name   = azurerm_resource_group.main.name
  revision              = "1"
  path                  = "bff"
  protocols             = ["https"]
  subscription_required = false
  import {
    content_format = "openapi+json"
    content_value  = file("${path.module}/../bff/openapi.json")
  }
}

resource "azurerm_api_management_api_operation_policy" "bff" {
  for_each            = var.spa_bff == null ? toset([]) : toset(["app", "script", "login", "callback", "profile", "logout"])
  operation_id        = each.key
  api_name            = azurerm_api_management_api.bff[0].name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  xml_content         = file("${path.module}/../bff/policies/${each.key}.xml")
  depends_on          = [azurerm_api_management_named_value.bff, azurerm_api_management_named_value.bff_secret]
}
