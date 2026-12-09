mock_provider "azurerm" {}

run "original_manual_job" {
  command = plan
  assert {
    condition     = length(azurerm_container_app_job.atlas_mirror) == 0 && length(azurerm_container_app_job.main.manual_trigger_config) == 1 && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "The base job remains manual and does not start a mirror."
  }
}

run "scheduled_mirror" {
  command = plan
  variables {
    enable_monitoring = false
    atlas_mirror = {
      image              = "example.azurecr.io/mirror@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      identity_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-example/providers/Microsoft.ManagedIdentity/userAssignedIdentities/mirror"
      identity_client_id = "00000000-0000-0000-0000-000000000002"
      atlas_secret_uri   = "https://example.vault.azure.net/secrets/atlas-uri"
      source_database    = "inventory"
      source_collection  = "invoices"
      workspace_id       = "00000000-0000-0000-0000-000000000003"
      mirror_id          = "00000000-0000-0000-0000-000000000004"
      table_name         = "Invoices"
    }
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      one(azurerm_container_app_job.atlas_mirror[0].schedule_trigger_config).cron_expression == "*/5 * * * *" &&
      azurerm_container_app_job.atlas_mirror[0].template[0].container[0].image == var.atlas_mirror.image &&
      one(azurerm_container_app_job.atlas_mirror[0].registry).identity == var.atlas_mirror.identity_id &&
      one(azurerm_container_app_job.atlas_mirror[0].secret).key_vault_secret_id == var.atlas_mirror.atlas_secret_uri &&
      one([for e in azurerm_container_app_job.atlas_mirror[0].template[0].container[0].env : e.secret_name if e.name == "ATLAS_URI"]) == "atlas-uri" &&
      one([for e in azurerm_container_app_job.atlas_mirror[0].template[0].container[0].env : e.value if e.name == "FABRIC_TABLE"]) == "Invoices"
    )
    error_message = "The scheduled worker must pull the supplied image with managed identity and read the Atlas URI via Key Vault."
  }
}

run "reject_unpinned_image" {
  command = plan
  variables {
    atlas_mirror = {
      image              = "example.azurecr.io/mirror:latest"
      identity_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/r/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id"
      identity_client_id = "00000000-0000-0000-0000-000000000002"
      atlas_secret_uri   = "https://example.vault.azure.net/secrets/atlas-uri"
      source_database    = "inventory"
      source_collection  = "invoices"
      workspace_id       = "00000000-0000-0000-0000-000000000003"
      mirror_id          = "00000000-0000-0000-0000-000000000004"
      table_name         = "Invoices"
    }
  }
  expect_failures = [var.atlas_mirror]
}
