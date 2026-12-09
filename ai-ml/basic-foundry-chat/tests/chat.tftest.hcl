mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      subscription_id = "00000000-0000-0000-0000-000000000001"
      tenant_id       = "00000000-0000-0000-0000-000000000002"
    }
  }
}

variables { prefix = "demoagent01" }

run "project_stage" {
  command = plan
  assert {
    condition = (
      azurerm_cognitive_account.foundry.kind == "AIServices" &&
      azurerm_cognitive_account.foundry.project_management_enabled && !azurerm_cognitive_account.foundry.local_auth_enabled &&
      azurerm_cognitive_account_project.chat.name == "chat" && azurerm_cognitive_account_project.chat.identity[0].type == "SystemAssigned" &&
      azurerm_cognitive_deployment.model.sku[0].name == "Standard" && azurerm_cognitive_deployment.model.model[0].version == "2025-11-13"
    )
    error_message = "The foundation must use a Foundry project and the reviewed regional model version."
  }
  assert {
    condition = (
      !azurerm_container_registry.images.admin_enabled && !azurerm_search_service.knowledge.local_authentication_enabled &&
      azurerm_role_assignment.project_pull.role_definition_name == "AcrPull" && length(azurerm_linux_web_app.ui) == 0 &&
      length(azurerm_role_assignment.search_reader) == 0 && length(azurerm_monitor_diagnostic_setting.foundry) == 1
    )
    error_message = "Keep the registry and search keyless and defer release-only resources."
  }
}

run "authenticated_ui_and_agent_access" {
  command = plan
  variables {
    ui = {
      client_id  = "00000000-0000-0000-0000-000000000003"
      image_tag  = "v1"
      secret_uri = "https://example-source.vault.azure.net/secrets/ui-login"
    }
    agent_principal_id = "00000000-0000-0000-0000-000000000004"
    enable_monitoring  = false
  }
  assert {
    condition = (
      azurerm_linux_web_app.ui[0].auth_settings_v2[0].require_authentication &&
      azurerm_linux_web_app.ui[0].auth_settings_v2[0].active_directory_v2[0].client_id == var.ui.client_id &&
      azurerm_linux_web_app.ui[0].app_settings.ENTRA_LOGIN_SECRET == "@Microsoft.KeyVault(SecretUri=${var.ui.secret_uri})" &&
      azurerm_linux_web_app.ui[0].site_config[0].application_stack[0].docker_image_name == "chat-ui:v1" &&
      azurerm_linux_web_app.ui[0].site_config[0].container_registry_use_managed_identity &&
      azurerm_linux_web_app.ui[0].app_settings.FOUNDRY_PROJECT_ENDPOINT == "https://demoagent01ai.services.ai.azure.com/api/projects/chat" &&
      azurerm_role_assignment.search_reader[0].principal_id == var.agent_principal_id &&
      azurerm_role_assignment.search_reader[0].role_definition_name == "Search Index Data Reader" &&
      length(azurerm_monitor_diagnostic_setting.foundry) == 0
    )
    error_message = "Protect the UI with tenant auth, call the project endpoint, and grant Search read to the actual hosted agent."
  }
}

run "reject_mutable_default_ui_tag" {
  command = plan
  variables {
    ui = {
      client_id  = "00000000-0000-0000-0000-000000000003"
      secret_uri = "https://example-source.vault.azure.net/secrets/ui-login"
      image_tag  = "latest"
    }
  }
  expect_failures = [var.ui]
}
