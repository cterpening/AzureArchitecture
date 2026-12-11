mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    override_during = plan
    defaults        = { id = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }
  mock_resource "azurerm_user_assigned_identity" {
    override_during = plan
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-midfed-dev/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-midfed-dev"
      principal_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}

run "default_service_account" {
  command = plan

  assert {
    condition = (
      azurerm_user_assigned_identity.main.name == "id-midfed-dev" &&
      azurerm_user_assigned_identity.main.resource_group_name == "rg-midfed-dev" &&
      azurerm_federated_identity_credential.aks.user_assigned_identity_id == azurerm_user_assigned_identity.main.id &&
      azurerm_federated_identity_credential.aks.name == "fed-aks-default-workload-sa" &&
      azurerm_federated_identity_credential.aks.subject == "system:serviceaccount:default:workload-sa" &&
      azurerm_federated_identity_credential.aks.issuer == "https://placeholder.oidc.eastus2.azmk8s.io" &&
      toset(azurerm_federated_identity_credential.aks.audience) == toset(["api://AzureADTokenExchange"])
    )
    error_message = "The default credential must bind the AKS subject, issuer and token exchange audience to the provisioned identity."
  }

  assert {
    condition = (
      azurerm_role_assignment.storage_reader.principal_id == azurerm_user_assigned_identity.main.principal_id &&
      azurerm_role_assignment.storage_reader.scope == data.azurerm_subscription.current.id &&
      azurerm_role_assignment.storage_reader.role_definition_name == "Storage Blob Data Reader" &&
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_log_analytics_workspace.main[0].retention_in_days == 30
    )
    error_message = "The identity must retain its subscription-scoped blob reader grant and default monitoring workspace."
  }
}

run "named_service_account_without_monitoring" {
  command = plan

  variables {
    workload                  = "billing"
    environment               = "stage"
    aks_oidc_issuer_url       = "https://eastus2.oic.prod-aks.azure.com/00000000-0000-0000-0000-000000000003/00000000-0000-0000-0000-000000000004/"
    service_account_namespace = "payments"
    service_account_name      = "invoice-reader"
    enable_monitoring         = false
  }

  override_resource {
    target          = azurerm_user_assigned_identity.main
    override_during = plan
    values = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-billing-stage/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-billing-stage"
      principal_id = "00000000-0000-0000-0000-000000000005"
    }
  }

  assert {
    condition = (
      azurerm_user_assigned_identity.main.name == "id-billing-stage" &&
      azurerm_user_assigned_identity.main.resource_group_name == "rg-billing-stage" &&
      azurerm_federated_identity_credential.aks.name == "fed-aks-payments-invoice-reader" &&
      azurerm_federated_identity_credential.aks.subject == "system:serviceaccount:payments:invoice-reader" &&
      azurerm_federated_identity_credential.aks.issuer == var.aks_oidc_issuer_url &&
      toset(azurerm_federated_identity_credential.aks.audience) == toset(["api://AzureADTokenExchange"]) &&
      azurerm_federated_identity_credential.aks.user_assigned_identity_id == azurerm_user_assigned_identity.main.id &&
      azurerm_role_assignment.storage_reader.principal_id == azurerm_user_assigned_identity.main.principal_id &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "A custom issuer, namespace and account must retain the exact token claims and identity when monitoring is disabled."
  }
}
