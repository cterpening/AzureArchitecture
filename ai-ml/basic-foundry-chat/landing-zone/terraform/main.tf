terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
    azapi   = { source = "Azure/azapi", version = "= 2.14.0" }
  }
}
provider "azurerm" {
  features {}
}
provider "azapi" { disable_default_output = true }

variable "create_foundry_endpoint" {
  type        = bool
  default     = true
  description = "Create the Foundry account private endpoint. Set false when the spoke already resolves and reaches an approved endpoint."
}

variable "settings" {
  description = "Workload-group resources and the platform-provided spoke subnets and central private DNS zones."
  type = object({
    resource_group        = string, site = string, plan = string, account = string, project = string
    agent_name            = string, agent_version = string, application = string, app_client_id = string
    registry              = string, image_digest = string, vault = string, login_secret = string, workspace_id = string
    integration_subnet_id = string, endpoint_subnet_id = string
    dns_zone_ids          = object({ sites = string, services = string, cognitive = string, openai = string })
  })
  validation {
    condition = (
      lower(var.settings.integration_subnet_id) != lower(var.settings.endpoint_subnet_id) &&
      can(regex("^sha256:[a-f0-9]{64}$", var.settings.image_digest)) &&
      can(regex("^[1-9][0-9]*$", var.settings.agent_version)) &&
      alltrue([for k, v in var.settings.dns_zone_ids : endswith(lower(v), "/privatednszones/${ {
        sites     = "privatelink.azurewebsites.net", services = "privatelink.services.ai.azure.com"
        cognitive = "privatelink.cognitiveservices.azure.com", openai = "privatelink.openai.azure.com"
      }[k]}")])
    )
    error_message = "Use separate delegated and endpoint subnets, a pinned image digest, a numbered prompt-agent version and all four central private DNS zones."
  }
}
data "azurerm_client_config" "current" {}
data "azurerm_resource_group" "workload" { name = var.settings.resource_group }
data "azurerm_cognitive_account" "foundry" {
  name                = var.settings.account
  resource_group_name = var.settings.resource_group
}
data "azurerm_service_plan" "chat" {
  name                = var.settings.plan
  resource_group_name = var.settings.resource_group
}
data "azurerm_container_registry" "workload" {
  name                = var.settings.registry
  resource_group_name = var.settings.resource_group
}
data "azurerm_key_vault" "workload" {
  name                = var.settings.vault
  resource_group_name = var.settings.resource_group
}
locals {
  tags = {
    Environment = "prod", Workload = "foundry-landing-zone-chat", ManagedBy = "Terraform"
    Owner       = "workload-team", CostCenter = "ai-platform", DataClassification = "Internal"
  }
  project_id           = "${data.azurerm_cognitive_account.foundry.id}/projects/${var.settings.project}"
  application_endpoint = "https://${var.settings.account}.services.ai.azure.com/api/projects/${var.settings.project}/applications/${var.settings.application}/protocols/openai"
  principal            = azurerm_user_assigned_identity.chat.principal_id
}

resource "azapi_resource" "application" {
  type      = "Microsoft.CognitiveServices/accounts/projects/applications@2025-12-01"
  name      = var.settings.application
  parent_id = local.project_id
  body = { properties = {
    displayName         = var.settings.application
    agents              = [{ agentName = var.settings.agent_name }]
    authorizationPolicy = { type = "Default" }
  } }
  lifecycle {
    precondition {
      condition     = data.azurerm_cognitive_account.foundry.kind == "AIServices" && !data.azurerm_cognitive_account.foundry.public_network_access_enabled && !data.azurerm_cognitive_account.foundry.local_auth_enabled
      error_message = "Use a private Foundry AIServices account with local authentication disabled."
    }
  }
}
resource "azapi_resource" "version" {
  type      = "Microsoft.CognitiveServices/accounts/projects/applications/agentDeployments@2025-12-01"
  parent_id = azapi_resource.application.id
  name      = "production"
  body = { properties = {
    displayName = "Production", deploymentType = "Managed"
    protocols   = [{ protocol = "Responses", version = "1.0" }]
    agents      = [{ agentName = var.settings.agent_name, agentVersion = var.settings.agent_version }]
  } }
}

resource "azurerm_user_assigned_identity" "chat" {
  name                = "${var.settings.site}-identity"
  location            = data.azurerm_service_plan.chat.location
  resource_group_name = var.settings.resource_group
  tags                = local.tags
}
resource "azurerm_role_assignment" "invoke" {
  scope              = azapi_resource.application.id
  role_definition_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/53ca6127-db72-4b80-b1b0-d745d6d5456d"
  principal_id       = local.principal
  principal_type     = "ServicePrincipal"
}
resource "azurerm_role_assignment" "pull" {
  scope                = data.azurerm_container_registry.workload.id
  role_definition_name = "AcrPull"
  principal_id         = local.principal
  principal_type       = "ServicePrincipal"
}
resource "azurerm_role_assignment" "login" {
  scope                = "${data.azurerm_key_vault.workload.id}/secrets/${var.settings.login_secret}"
  role_definition_name = "Key Vault Secrets User"
  principal_id         = local.principal
  principal_type       = "ServicePrincipal"
}

resource "azurerm_linux_web_app" "chat" {
  name                = var.settings.site
  location            = data.azurerm_service_plan.chat.location
  resource_group_name = var.settings.resource_group
  service_plan_id     = data.azurerm_service_plan.chat.id
  tags                = local.tags

  https_only                                     = true
  public_network_access_enabled                  = false
  virtual_network_subnet_id                      = var.settings.integration_subnet_id
  vnet_image_pull_enabled                        = true
  key_vault_reference_identity_id                = azurerm_user_assigned_identity.chat.id
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.chat.id]
  }
  site_config {
    always_on                                     = true
    ftps_state                                    = "Disabled"
    minimum_tls_version                           = "1.2"
    vnet_route_all_enabled                        = true
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = azurerm_user_assigned_identity.chat.client_id
    application_stack {
      docker_registry_url = "https://${data.azurerm_container_registry.workload.login_server}"
      docker_image_name   = "landing-chat@${var.settings.image_digest}"
    }
  }
  app_settings = {
    AZURE_CLIENT_ID     = azurerm_user_assigned_identity.chat.client_id
    FOUNDRY_APPLICATION = local.application_endpoint
    WEBSITES_PORT       = "8000"
    ENTRA_LOGIN_SECRET  = "@Microsoft.KeyVault(SecretUri=${data.azurerm_key_vault.workload.vault_uri}secrets/${var.settings.login_secret})"
  }
  auth_settings_v2 {
    auth_enabled           = true
    require_authentication = true
    require_https          = true
    default_provider       = "azureactivedirectory"
    unauthenticated_action = "RedirectToLoginPage"
    active_directory_v2 {
      client_id                  = var.settings.app_client_id
      tenant_auth_endpoint       = "https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}/v2.0"
      allowed_audiences          = [var.settings.app_client_id]
      client_secret_setting_name = "ENTRA_LOGIN_SECRET"
    }
    login {}
  }
  depends_on = [azurerm_role_assignment.pull, azurerm_role_assignment.login, azurerm_role_assignment.invoke, azapi_resource.version]
}

resource "azurerm_private_endpoint" "workload" {
  for_each            = toset(var.create_foundry_endpoint ? ["sites", "account"] : ["sites"])
  name                = "${var.settings.site}-${each.key}-pe"
  location            = data.azurerm_service_plan.chat.location
  resource_group_name = var.settings.resource_group
  subnet_id           = var.settings.endpoint_subnet_id
  tags                = local.tags
  private_service_connection {
    name                           = each.key
    is_manual_connection           = false
    private_connection_resource_id = each.key == "sites" ? azurerm_linux_web_app.chat.id : data.azurerm_cognitive_account.foundry.id
    subresource_names              = [each.key]
  }
  private_dns_zone_group {
    name = "platform"
    private_dns_zone_ids = each.key == "sites" ? [var.settings.dns_zone_ids.sites] : [
      var.settings.dns_zone_ids.services, var.settings.dns_zone_ids.cognitive, var.settings.dns_zone_ids.openai
    ]
  }
}
resource "azurerm_monitor_diagnostic_setting" "chat" {
  name                       = "chat-workload"
  target_resource_id         = azurerm_linux_web_app.chat.id
  log_analytics_workspace_id = var.settings.workspace_id
  enabled_log { category = "AppServiceHTTPLogs" }
  enabled_log { category = "AppServiceConsoleLogs" }
}
output "application_scope" { value = azapi_resource.application.id }
output "chat_identity" { value = azurerm_user_assigned_identity.chat.principal_id }
