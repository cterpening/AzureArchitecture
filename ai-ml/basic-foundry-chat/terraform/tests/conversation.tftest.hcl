mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { subscription_id = "00000000-0000-0000-0000-000000000001", tenant_id = "00000000-0000-0000-0000-000000000002" }
  }
}
variables { prefix = "democalls123" }

run "default_excludes_call_resources" {
  command = plan
  assert {
    condition     = length(azurerm_storage_account.calls) == 0 && length(azurerm_role_assignment.calls) == 0 && length(azurerm_container_app_job.calls) == 0
    error_message = "The base starter must run independently of the call workload."
  }
}
run "prepare_private_call_resources" {
  command = plan
  variables { conversation = {} }
  assert {
    condition = (
      !azurerm_storage_account.calls[0].shared_access_key_enabled && !azurerm_storage_account.calls[0].allow_nested_items_to_be_public &&
      azurerm_storage_container.calls["recordings"].container_access_type == "private" && azurerm_storage_container.calls["insights"].container_access_type == "private" &&
      azurerm_cognitive_deployment.call_embeddings[0].model[0].name == "text-embedding-3-large" && azurerm_cognitive_deployment.call_embeddings[0].sku[0].name == "Standard" &&
      length(azurerm_container_app_job.calls) == 0 && length(azurerm_role_assignment.calls) == 6
    )
    error_message = "Stage the scoped worker access, private containers and regional embedding model."
  }
}
run "release_scheduled_worker" {
  command = plan
  variables { conversation = { image_digest = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", embedding_capacity = 5 } }
  assert {
    condition = (
      azurerm_container_app_job.calls[0].schedule_trigger_config[0].cron_expression == "0 2 * * *" &&
      azurerm_container_app_job.calls[0].identity[0].type == "UserAssigned" && azurerm_cognitive_deployment.call_embeddings[0].sku[0].capacity == 5 &&
      azurerm_role_assignment.calls["index"].role_definition_name == "Search Index Data Contributor" &&
      azurerm_role_assignment.calls["recordings"].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.calls["insights"].role_definition_name == "Storage Blob Data Contributor"
    )
    error_message = "Release the scheduled, identity-authenticated writer only for a pinned image."
  }
}
run "reject_tag" {
  command = plan
  variables { conversation = { image_digest = "latest" } }
  expect_failures = [var.conversation]
}
