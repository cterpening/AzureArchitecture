module "cognitive_openai" {
  source  = "Azure/avm-res-cognitiveservices-account/azurerm"
  version = "0.14.0"

  name                  = local.ai_services_name
  location              = azurerm_resource_group.main.location
  kind                  = "OpenAI"
  sku_name              = "S0"
  tags                  = local.common_tags
  custom_subdomain_name = local.ai_services_name
  parent_id             = azurerm_resource_group.main.id
  enable_telemetry      = var.enable_avm_telemetry
}

resource "azurerm_cognitive_deployment" "models" {
  for_each             = { for d in var.openai_deployments : d.name => d }
  name                 = each.value.name
  cognitive_account_id = module.cognitive_openai.resource_id

  model {
    format  = "OpenAI"
    name    = each.value.model
    version = each.value.version
  }

  sku {
    name     = "Standard"
    capacity = each.value.capacity
  }
}

resource "azurerm_role_assignment" "aks_openai" {
  scope                = module.cognitive_openai.resource_id
  role_definition_name = "Cognitive Services OpenAI User"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}
