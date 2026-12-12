mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
  mock_data "azurerm_container_app_environment" {
    defaults = {
      id             = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.App/managedEnvironments/private-env"
      default_domain = "shared.eastus2.azurecontainerapps.io"
    }
  }
  mock_resource "azurerm_user_assigned_identity" {
    override_during = plan
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/pilot"
      principal_id = "00000000-0000-0000-0000-000000000016"
      client_id    = "00000000-0000-0000-0000-000000000017"
    }
  }
}
variables {
  name                = "supply"
  location            = "eastus2"
  resource_group_name = "rg-avm-test"
  environment_name    = "private-env"
  workspace_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.OperationalInsights/workspaces/ops"
  registry            = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.ContainerRegistry/registries/pilotregistry", host = "pilotregistry.azurecr.io" }
  model               = { account_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.CognitiveServices/accounts/pilot-openai", subdomain = "pilot-openai", deployment = "structured" }
  cosmos_account_name = "stock-documents"
  tenant_id           = "00000000-0000-0000-0000-000000000003"
  audiences           = { workflow = "00000000-0000-0000-0000-000000000004", stockroom = "00000000-0000-0000-0000-000000000005" }
  image               = "pilotregistry.azurecr.io/stock@sha256:1111111111111111111111111111111111111111111111111111111111111111"
  owner               = "pilot-operations"
  cost_center         = "CC-100"
  environment         = "dev"
}

run "isolated_services" {
  command = plan
  assert {
    condition     = alltrue([for app in azurerm_container_app.service : app.ingress[0].external_enabled == false && app.template[0].min_replicas == 1 && app.template[0].container[0].image == var.image && app.template[0].container[0].readiness_probe[0].path == "/health"])
    error_message = "Both apps must use the private ingress and the reviewed image."
  }
  assert {
    condition     = endswith(azurerm_cosmosdb_sql_role_assignment.ledger["workflow"].scope, "/dbs/supply-pilot/colls/requests") && endswith(azurerm_cosmosdb_sql_role_assignment.ledger["stockroom"].scope, "/dbs/supply-pilot/colls/orders") && azurerm_role_assignment.model.scope == var.model.account_id && length(azurerm_role_assignment.registry) == 2
    error_message = "Keep the workflow and the stockroom on separate ledgers."
  }
  assert {
    condition     = contains([for e in azurerm_container_app.service["workflow"].template[0].container[0].env : e.value if e.name == "STOCKROOM_URL"], "https://supply-stockroom.internal.shared.eastus2.azurecontainerapps.io") && !contains([for e in azurerm_container_app.service["stockroom"].template[0].container[0].env : e.name], "MODEL_DEPLOYMENT")
    error_message = "The coordinator needs the internal HTTPS address and exclusive inference settings."
  }
}
run "tagged_image" {
  command = plan
  variables { image = "pilotregistry.azurecr.io/stock:latest" }
  expect_failures = [var.image]
}
run "wrong_registry" {
  command = plan
  variables { image = "elsewhere.azurecr.io/stock@sha256:1111111111111111111111111111111111111111111111111111111111111111" }
  expect_failures = [var.image]
}
run "duplicate_audience" {
  command = plan
  variables { audiences = { workflow = "00000000-0000-0000-0000-000000000004", stockroom = "00000000-0000-0000-0000-000000000004" } }
  expect_failures = [var.audiences]
}
run "invalid_model_subdomain" {
  command = plan
  variables { model = { account_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.CognitiveServices/accounts/pilot-openai", subdomain = "outside.example/", deployment = "model" } }
  expect_failures = [var.model]
}
