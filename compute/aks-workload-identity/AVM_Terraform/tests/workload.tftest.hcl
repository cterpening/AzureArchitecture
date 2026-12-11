mock_provider "azapi" {
  mock_resource "azapi_resource" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test/providers/Microsoft.ContainerService/managedClusters/aks-test", output = { properties = { oidcIssuerProfile = { issuerURL = "https://issuer.example.test/" }, identityProfile = { kubeletidentity = { objectId = "00000000-0000-0000-0000-000000000004", clientId = "00000000-0000-0000-0000-000000000005" } }, addonProfiles = { azureKeyvaultSecretsProvider = { identity = { objectId = "00000000-0000-0000-0000-000000000006", clientId = "00000000-0000-0000-0000-000000000007", resourceId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/kv" } } } } } }
  }
  mock_data "azapi_client_config" {
    override_during = plan
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test", location = "eastus2" }
  }

  mock_resource "azurerm_resource_group" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-avm-test" }
  }
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000002"
      object_id       = "00000000-0000-0000-0000-000000000003"
      subscription_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}

run "bounded_transfer_queue" {
  command = plan
  variables {
    enable_monitoring = false
    transaction_batch = {
      namespace_name = "transferworkerfixture"
      sql_host       = "retail.00001111.database.windows.net"
      database       = "retail"
    }
  }
  override_resource {
    target          = azurerm_servicebus_queue.batch
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ServiceBus/namespaces/transferworkerfixture/queues/transfers" }
  }
  assert {
    condition = (
      azurerm_servicebus_namespace.batch[0].sku == "Premium" &&
      !azurerm_servicebus_namespace.batch[0].local_auth_enabled &&
      azurerm_servicebus_queue.batch[0].max_delivery_count == 8 &&
      azurerm_servicebus_queue.batch[0].lock_duration == "PT1M" &&
      azurerm_federated_identity_credential.batch[0].subject == "system:serviceaccount:batch:transfer-worker" &&
      azurerm_role_assignment.batch_receiver[0].scope == azurerm_servicebus_queue.batch[0].id &&
      azurerm_role_assignment.batch_receiver[0].role_definition_name == "Azure Service Bus Data Receiver" &&
      output.transaction_batch_contract.brokerHost == "transferworkerfixture.servicebus.windows.net" &&
      output.transaction_batch_contract.database == "retail"
    )
    error_message = "Require a bounded Premium JMS queue with federated receiver access at queue scope."
  }
}

run "batch_disabled" {
  command = plan
  assert {
    condition     = output.transaction_batch_contract == null && length(azurerm_servicebus_queue.batch) == 0 && length(azurerm_user_assigned_identity.batch) == 0
    error_message = "Production transfer resources are opt-in."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.cluster_aks.name == "aks-${local.prefix}"
    error_message = "The cluster_aks module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.cluster_aks.name == "aks-${local.prefix}"
    error_message = "The cluster_aks module must preserve the starter workload configuration."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.law) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
