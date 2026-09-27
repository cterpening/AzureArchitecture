# ---------------------------------------------------------------------------
# Azure AI Hub (Machine Learning Workspace — AI Foundry hub type)
# ---------------------------------------------------------------------------

resource "azurerm_machine_learning_workspace" "hub" {
  name                    = local.ai_hub_name
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  application_insights_id = azurerm_application_insights.main.id
  key_vault_id            = azurerm_key_vault.main.id
  storage_account_id      = azurerm_storage_account.main.id
  tags                    = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }

  primary_user_assigned_identity = azurerm_user_assigned_identity.main.id
}

# ---------------------------------------------------------------------------
# Azure AI Project (child workspace of the hub)
# ---------------------------------------------------------------------------

resource "azurerm_machine_learning_workspace" "project" {
  name                    = local.ai_project_name
  resource_group_name     = azurerm_resource_group.main.name
  location                = azurerm_resource_group.main.location
  application_insights_id = azurerm_application_insights.main.id
  key_vault_id            = azurerm_key_vault.main.id
  storage_account_id      = azurerm_storage_account.main.id
  tags                    = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }

  primary_user_assigned_identity = azurerm_user_assigned_identity.main.id
}
