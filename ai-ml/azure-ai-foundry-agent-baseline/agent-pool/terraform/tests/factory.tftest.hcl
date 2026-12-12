mock_provider "azapi" {
  mock_data "azapi_resource" {
    override_during = plan
    defaults        = { output = { properties = { apiServerAccessProfile = { enablePrivateCluster = true }, securityProfile = { workloadIdentity = { enabled = true } }, oidcIssuerProfile = { enabled = true, issuerURL = "https://example.oic.prod-aks.azure.com/pilot/" } } } }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
  mock_resource "azurerm_user_assigned_identity" {
    override_during = plan
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/pilot-factory"
      principal_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
variables {
  name                = "pilot"
  location            = "eastus2"
  resource_group_name = "rg-avm-test"
  cluster_name        = "private-aks"
  model_account_name  = "models"
  search_name         = "utterances"
  cosmos_account_name = "factory-history"
  workspace_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.OperationalInsights/workspaces/ops"
  owner               = "supply"
  cost_center         = "CC-100"
  environment         = "dev"
}
run "identity_and_storage" {
  command = plan
  assert {
    condition     = azurerm_federated_identity_credential.factory.subject == "system:serviceaccount:agent-pool:factory" && azurerm_federated_identity_credential.factory.issuer == data.azapi_resource.cluster.output.properties.oidcIssuerProfile.issuerURL && azurerm_role_assignment.search.role_definition_name == "Search Index Data Reader" && azurerm_role_assignment.model.role_definition_name == "Cognitive Services OpenAI User"
    error_message = "Bind only the factory service account and the read and inference roles."
  }
  assert {
    condition     = azurerm_cosmosdb_sql_container.history.default_ttl == 3600 && endswith(azurerm_cosmosdb_sql_role_assignment.history.scope, "/dbs/pilot-pool/colls/conversations") && azurerm_cosmosdb_sql_container.history.partition_key_paths[0] == "/conversation"
    error_message = "Limit factory storage access to the expiring conversation container."
  }
}
run "public_cluster" {
  command = plan
  override_data {
    target = data.azapi_resource.cluster
    values = { output = { properties = { apiServerAccessProfile = { enablePrivateCluster = false }, securityProfile = { workloadIdentity = { enabled = true } }, oidcIssuerProfile = { enabled = true, issuerURL = "https://example.oic.prod-aks.azure.com/pilot/" } } } }
  }
  expect_failures = [data.azapi_resource.cluster]
}
run "insecure_issuer" {
  command = plan
  override_data {
    target = data.azapi_resource.cluster
    values = { output = { properties = { apiServerAccessProfile = { enablePrivateCluster = true }, securityProfile = { workloadIdentity = { enabled = true } }, oidcIssuerProfile = { enabled = true, issuerURL = "http://invalid.test/" } } } }
  }
  expect_failures = [data.azapi_resource.cluster]
}
