mock_provider "azurerm" {
  override_during = plan
  mock_data "azurerm_client_config" {
    defaults = {
      "subscription_id" = "00000000-0000-0000-0000-000000000001",
      "tenant_id"       = "dddddddd-dddd-dddd-dddd-dddddddddddd"
    }
  }
  mock_data "azurerm_service_plan" {
    defaults = {
      "id"       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Web/serverFarms/webplan",
      "location" = "eastus"
    }
  }
  mock_data "azurerm_cognitive_account" {
    defaults = {
      "id"                            = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.CognitiveServices/accounts/foundry",
      "kind"                          = "AIServices",
      "public_network_access_enabled" = false,
      "local_auth_enabled"            = false
    }
  }
  mock_data "azurerm_key_vault" {
    defaults = {
      "id"        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.KeyVault/vaults/chatvault",
      "vault_uri" = "https://chatvault.vault.azure.net/"
    }
  }
  mock_data "azurerm_container_registry" {
    defaults = {
      "id"           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.ContainerRegistry/registries/chatregistry",
      "login_server" = "chatregistry.azurecr.io"
    }
  }
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      "id"           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.ManagedIdentity/userAssignedIdentities/chat-lz-fixture-identity",
      "principal_id" = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
      "client_id"    = "cccccccc-cccc-cccc-cccc-cccccccccccc"
    }
  }
  mock_resource "azurerm_linux_web_app" {
    defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Web/sites/chat-lz-fixture" }
  }
}
mock_provider "azapi" {}
override_resource {
  target          = azapi_resource.application
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.CognitiveServices/accounts/foundry/projects/workload/applications/chat" }
}
variables { settings = {
  "resource_group"        = "rg-ai",
  "site"                  = "chat-lz-fixture",
  "plan"                  = "webplan",
  "account"               = "foundry",
  "project"               = "workload",
  "agent_name"            = "inventory",
  "agent_version"         = "3",
  "application"           = "chat",
  "app_client_id"         = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
  "registry"              = "chatregistry",
  "image_digest"          = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
  "vault"                 = "chatvault",
  "login_secret"          = "easy-login",
  "workspace_id"          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.OperationalInsights/workspaces/logs",
  "integration_subnet_id" = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Network/virtualNetworks/spoke/subnets/integration",
  "endpoint_subnet_id"    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.Network/virtualNetworks/spoke/subnets/endpoints",
  "dns_zone_ids" = {
    "sites"     = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.azurewebsites.net",
    "services"  = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.services.ai.azure.com",
    "cognitive" = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.cognitiveservices.azure.com",
    "openai"    = "/subscriptions/00000000-0000-0000-0000-000000000009/resourceGroups/hub/providers/Microsoft.Network/privateDnsZones/privatelink.openai.azure.com"
  }
} }

run "private_workload" {
  command = plan
  assert {
    condition     = azurerm_role_assignment.invoke.scope == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.CognitiveServices/accounts/foundry/projects/workload/applications/chat" && endswith(azurerm_role_assignment.invoke.role_definition_id, "/53ca6127-db72-4b80-b1b0-d745d6d5456d") && azurerm_role_assignment.invoke.principal_id == "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
    error_message = "Assign Foundry User to the chat workload only at its application scope."
  }
  assert {
    condition     = azurerm_linux_web_app.chat.app_settings["AZURE_CLIENT_ID"] == "cccccccc-cccc-cccc-cccc-cccccccccccc" && azurerm_linux_web_app.chat.site_config[0].container_registry_managed_identity_client_id == "cccccccc-cccc-cccc-cccc-cccccccccccc" && azurerm_linux_web_app.chat.app_settings["FOUNDRY_APPLICATION"] == "https://foundry.services.ai.azure.com/api/projects/workload/applications/chat/protocols/openai" && azurerm_linux_web_app.chat.auth_settings_v2[0].require_authentication
    error_message = "Wire the same managed identity to the image pull and fixed application endpoint, and require user sign-in."
  }
  assert {
    condition     = !azurerm_linux_web_app.chat.public_network_access_enabled && azurerm_linux_web_app.chat.site_config[0].vnet_route_all_enabled && azurerm_linux_web_app.chat.vnet_image_pull_enabled && azurerm_linux_web_app.chat.virtual_network_subnet_id == var.settings.integration_subnet_id && azurerm_private_endpoint.workload["account"].subnet_id == var.settings.endpoint_subnet_id && toset(azurerm_private_endpoint.workload["account"].private_dns_zone_group[0].private_dns_zone_ids) == toset([var.settings.dns_zone_ids.cognitive, var.settings.dns_zone_ids.openai, var.settings.dns_zone_ids.services]) && one(azurerm_private_endpoint.workload["sites"].private_dns_zone_group[0].private_dns_zone_ids) == var.settings.dns_zone_ids.sites
    error_message = "Use the workload spoke and the platform's four existing DNS zones."
  }
  assert {
    condition     = azapi_resource.version.parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.CognitiveServices/accounts/foundry/projects/workload/applications/chat" && azapi_resource.version.body.properties.agents[0].agentVersion == "3" && azapi_resource.version.body.properties.protocols[0].protocol == "Responses" && endswith(azurerm_role_assignment.login.scope, "/secrets/easy-login") && endswith(azurerm_role_assignment.pull.scope, "/registries/chatregistry") && azurerm_monitor_diagnostic_setting.chat.log_analytics_workspace_id == var.settings.workspace_id
    error_message = "Pin the deployed agent, restrict the auxiliary grants and send workload logs to the designated workspace."
  }
}

run "reject_public_account" {
  command = plan
  override_data {
    target          = data.azurerm_cognitive_account.foundry
    override_during = plan
    values = {
      "id"                            = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ai/providers/Microsoft.CognitiveServices/accounts/foundry",
      "kind"                          = "AIServices",
      "public_network_access_enabled" = true,
      "local_auth_enabled"            = false
    }
  }
  expect_failures = [azapi_resource.application]
}

run "reuse_approved_foundry_endpoint" {
  command = plan
  variables { create_foundry_endpoint = false }
  assert {
    condition     = keys(azurerm_private_endpoint.workload) == ["sites"]
    error_message = "Create only the App Service endpoint when the Foundry endpoint already exists."
  }
}

run "reject_shared_subnet" {
  command = plan
  variables { settings = merge(var.settings, { endpoint_subnet_id = var.settings.integration_subnet_id }) }
  expect_failures = [var.settings]
}

run "reject_mutable_image" {
  command = plan
  variables { settings = merge(var.settings, { image_digest = "latest" }) }
  expect_failures = [var.settings]
}

run "reject_incorrect_dns_zone" {
  command = plan
  variables { settings = merge(var.settings, { dns_zone_ids = merge(var.settings.dns_zone_ids, { services = var.settings.dns_zone_ids.sites }) }) }
  expect_failures = [var.settings]
}
