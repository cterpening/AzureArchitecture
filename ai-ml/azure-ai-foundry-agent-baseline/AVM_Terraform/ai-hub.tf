# ---------------------------------------------------------------------------
# Azure AI Hub (Machine Learning Workspace — AI Foundry hub type)
# ---------------------------------------------------------------------------

module "ml_hub" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                           = local.ai_hub_name
  resource_group_name            = azurerm_resource_group.main.name
  location                       = azurerm_resource_group.main.location
  tags                           = local.common_tags
  primary_user_assigned_identity = { resource_id = azurerm_user_assigned_identity.main.id }
  managed_identities             = { user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id] }
  public_network_access_enabled  = true
  application_insights           = { resource_id = azurerm_application_insights.main.id }
  key_vault                      = { resource_id = azurerm_key_vault.main.id }
  storage_account                = { resource_id = azurerm_storage_account.main.id }
  enable_telemetry               = var.enable_avm_telemetry
}

# ---------------------------------------------------------------------------
# Azure AI Project (child workspace of the hub)
# ---------------------------------------------------------------------------

module "ml_project" {
  source  = "Azure/avm-res-machinelearningservices-workspace/azurerm"
  version = "0.10.0"

  name                           = local.ai_project_name
  resource_group_name            = azurerm_resource_group.main.name
  location                       = azurerm_resource_group.main.location
  tags                           = local.common_tags
  primary_user_assigned_identity = { resource_id = azurerm_user_assigned_identity.main.id }
  managed_identities             = { user_assigned_resource_ids = [azurerm_user_assigned_identity.main.id] }
  public_network_access_enabled  = true
  application_insights           = { resource_id = azurerm_application_insights.main.id }
  key_vault                      = { resource_id = azurerm_key_vault.main.id }
  storage_account                = { resource_id = azurerm_storage_account.main.id }
  enable_telemetry               = var.enable_avm_telemetry
}
