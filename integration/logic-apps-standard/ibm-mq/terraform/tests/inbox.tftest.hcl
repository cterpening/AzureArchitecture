mock_provider "azurerm" {
  mock_data "azurerm_logic_app_standard" {
    defaults = {
      id       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Web/sites/workflows"
      identity = [{ type = "SystemAssigned", principal_id = "33333333-3333-3333-3333-333333333333" }]
    }
  }
  mock_data "azurerm_storage_account" {
    defaults = {
      id                    = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/inboxpilot"
      primary_blob_endpoint = "https://inboxpilot.blob.core.windows.net/"
    }
  }
  mock_data "azurerm_key_vault" {
    defaults = {
      id        = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.KeyVault/vaults/pilot-secrets"
      vault_uri = "https://pilot-secrets.vault.azure.net/"
    }
  }
}

variables {
  resource_group       = "test"
  site_name            = "workflows"
  storage_name         = "inboxpilot"
  vault_name           = "pilot-secrets"
  password_secret_name = "queue-reader"
}

run "scope_inbox_and_credential" {
  command = plan
  assert {
    condition = (
      azurerm_storage_container.receipts.container_access_type == "private" &&
      endswith(azurerm_role_assignment.inbox.scope, "/blobServices/default/containers/ibm-mq-receipts") &&
      azurerm_role_assignment.inbox.role_definition_name == "Storage Blob Data Contributor" &&
      endswith(azurerm_role_assignment.sender.scope, "/queueServices/default/queues/ibm-mq-ready") &&
      azurerm_role_assignment.sender.role_definition_name == "Storage Queue Data Message Sender" &&
      azurerm_role_assignment.password.role_definition_name == "Key Vault Secrets User" &&
      endswith(azurerm_role_assignment.password.scope, "/secrets/queue-reader") &&
      output.inbox_url == "https://inboxpilot.blob.core.windows.net/ibm-mq-receipts" &&
      output.password_reference == "@Microsoft.KeyVault(SecretUri=https://pilot-secrets.vault.azure.net/secrets/queue-reader)"
    )
    error_message = "Only the named inbox and individual password reference may be used by this pilot."
  }
}
