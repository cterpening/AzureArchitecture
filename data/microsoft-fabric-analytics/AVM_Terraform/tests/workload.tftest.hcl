mock_provider "azapi" {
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
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}

variables {
  project_name    = "avmtest"
  resource_suffix = "avm01"
}

run "protected_secondary_archive" {
  command = plan
  variables {
    enable_monitoring = false
    location          = "westus2"
    federated_product = {
      storage_account_name  = "meshproductexample"
      workspace_id          = "00000000-0000-0000-0000-000000000011"
      identity_principal_id = "00000000-0000-0000-0000-000000000022"
      producer_group_id     = "00000000-0000-0000-0000-000000000033"
      publisher_subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/publisher"
      recovery_archive = {
        writer_object_id = "00000000-0000-0000-0000-000000000055"
        reader_object_id = "00000000-0000-0000-0000-000000000066"
        retention_days   = 35
      }
    }
  }
  override_resource {
    target          = azapi_resource.product
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample" }
  }
  override_resource {
    target          = azapi_resource.published
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample/blobServices/default/containers/published" }
  }
  override_resource {
    target          = azapi_resource.checkpoints
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample/blobServices/default/containers/recovery-checkpoints" }
  }
  assert {
    condition = (
      azapi_resource.checkpoints[0].body.properties.publicAccess == "None" &&
      azapi_resource.checkpoint_retention[0].parent_id == azapi_resource.checkpoints[0].id &&
      azapi_resource.checkpoint_retention[0].body.properties.immutabilityPeriodSinceCreationInDays == 35 &&
      azurerm_role_assignment.checkpoint_writer[0].scope == azapi_resource.checkpoints[0].id &&
      azurerm_role_assignment.checkpoint_writer[0].principal_id == var.federated_product.recovery_archive.writer_object_id &&
      azurerm_role_assignment.checkpoint_writer[0].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.checkpoint_reader[0].scope == azapi_resource.checkpoints[0].id &&
      azurerm_role_assignment.checkpoint_reader[0].principal_id == var.federated_product.recovery_archive.reader_object_id &&
      azurerm_role_assignment.checkpoint_reader[0].role_definition_name == "Storage Blob Data Reader" &&
      output.recovery_contract.region == "westus2" &&
      output.recovery_contract.archiveUrl == "https://meshproductexample.blob.core.windows.net/recovery-checkpoints"
    )
    error_message = "Require a private retained archive with separately scoped capture and recovery grants."
  }
}

run "warehouse_ingest_permissions" {
  command = plan
  variables {
    enable_monitoring = false
    federated_product = {
      storage_account_name  = "meshproductexample"
      workspace_id          = "00000000-0000-0000-0000-000000000011"
      identity_principal_id = "00000000-0000-0000-0000-000000000022"
      producer_group_id     = "00000000-0000-0000-0000-000000000033"
      publisher_subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/publisher"
      warehouse_ingest      = true
    }
  }
  override_resource {
    target          = azapi_resource.product
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample" }
  }
  override_resource {
    target          = azapi_resource.published
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample/blobServices/default/containers/published" }
  }
  override_resource {
    target          = azapi_resource.warehouse_landing
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/meshproductexample/blobServices/default/containers/warehouse-ingest" }
  }
  assert {
    condition = (
      azapi_resource.warehouse_landing[0].body.properties.publicAccess == "None" &&
      azapi_resource.warehouse_landing[0].parent_id == "${azapi_resource.product[0].id}/blobServices/default" &&
      azurerm_role_assignment.warehouse_source_reader[0].scope == azapi_resource.warehouse_landing[0].id &&
      azurerm_role_assignment.warehouse_source_reader[0].principal_id == var.federated_product.identity_principal_id &&
      azurerm_role_assignment.warehouse_source_reader[0].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.warehouse_source_publisher[0].scope == azapi_resource.warehouse_landing[0].id &&
      azurerm_role_assignment.warehouse_source_publisher[0].principal_id == var.federated_product.producer_group_id &&
      output.warehouse_contract.sourceRoot == "https://meshproductexample.dfs.core.windows.net/warehouse-ingest"
    )
    error_message = "The warehouse must read from the private, workspace-authorized source. Publishers write only at the container scope."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = output.recovery_contract == null && length(azapi_resource.checkpoints) == 0 && length(azapi_resource.checkpoint_retention) == 0 && length(azurerm_role_assignment.checkpoint_reader) == 0 && length(azurerm_role_assignment.checkpoint_writer) == 0
    error_message = "Enable the recovery archive explicitly."
  }
  assert {
    condition     = output.warehouse_contract == null && length(azapi_resource.warehouse_landing) == 0
    error_message = "Do not provision the warehouse staging container by default."
  }
  assert {
    condition     = length(module.capacity_main) == 0
    error_message = "Provision the Fabric capacity only when its administrator, name, and SKU are supplied."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
    fabric_capacity      = { name = "avmtestcapacity", sku = "F2", administrator_upn = "fabric-admin@example.test" }
  }
  assert {
    condition     = length(module.capacity_main) == 1
    error_message = "Provision the Fabric capacity only when its administrator, name, and SKU are supplied."
  }
  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Workspace creation must follow the workload monitoring input."
  }
}
