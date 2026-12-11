mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "random" {}
mock_provider "azapi" {}

override_resource {
  target          = azapi_resource.product
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/meshproductexample"
  }
}
override_resource {
  target          = azapi_resource.published
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/rg-test/providers/Microsoft.Storage/storageAccounts/meshproductexample/blobServices/default/containers/published"
  }
}
variables {
  project_name    = "meshdemo"
  resource_suffix = "sample"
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

run "default_supporting_infrastructure" {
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
    condition     = length(azapi_resource.capacity) == 0 && length(azapi_resource.product) == 0 && length(azurerm_role_assignment.workspace_reader) == 0 && output.shortcut_contract == null && length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Default deployments should retain baseline infrastructure and monitoring."
  }
}

run "governed_product_and_optional_capacity" {
  command = plan
  variables {
    enable_monitoring = false
    fabric_capacity = {
      name              = "fabricmeshdemo"
      sku               = "F4"
      administrator_upn = "owner@example.org"
    }
    federated_product = {
      storage_account_name  = "meshproductexample"
      workspace_id          = "00000000-0000-0000-0000-000000000011"
      identity_principal_id = "00000000-0000-0000-0000-000000000022"
      producer_group_id     = "00000000-0000-0000-0000-000000000033"
      publisher_subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/rg-publisher/providers/Microsoft.Network/virtualNetworks/publisher/subnets/ingestion"
    }
  }
  assert {
    condition = (
      azapi_resource.product[0].body.properties.networkAcls.defaultAction == "Deny" &&
      azapi_resource.product[0].body.properties.networkAcls.bypass == "None" &&
      azapi_resource.product[0].body.properties.networkAcls.virtualNetworkRules == [{ id = var.federated_product.publisher_subnet_id, action = "Allow" }] &&
      azapi_resource.product[0].body.properties.networkAcls.resourceAccessRules == [{ tenantId = "00000000-0000-0000-0000-000000000001", resourceId = "/subscriptions/00000000-0000-0000-0000-000000000000/resourcegroups/Fabric/providers/Microsoft.Fabric/workspaces/${var.federated_product.workspace_id}" }] &&
      !azapi_resource.product[0].body.properties.allowSharedKeyAccess &&
      !azapi_resource.product[0].body.properties.allowBlobPublicAccess
    )
    error_message = "Allow only the approved Fabric workspace and publisher subnet, with Entra authentication."
  }
  assert {
    condition = (
      azapi_resource.published[0].name == "published" && azapi_resource.published[0].parent_id == "${azapi_resource.product[0].id}/blobServices/default" &&
      azurerm_role_assignment.workspace_delegator[0].scope == azapi_resource.product[0].id && azurerm_role_assignment.workspace_delegator[0].role_definition_name == "Storage Blob Delegator" &&
      azurerm_role_assignment.workspace_reader[0].scope == azapi_resource.published[0].id && azurerm_role_assignment.workspace_reader[0].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.workspace_delegator[0].principal_id == var.federated_product.identity_principal_id && azurerm_role_assignment.workspace_reader[0].principal_id == var.federated_product.identity_principal_id &&
      azurerm_role_assignment.publisher[0].scope == azapi_resource.published[0].id && azurerm_role_assignment.publisher[0].role_definition_name == "Storage Blob Data Contributor" &&
      azurerm_role_assignment.publisher[0].principal_type == "Group" && azurerm_role_assignment.publisher[0].principal_id == var.federated_product.producer_group_id &&
      output.shortcut_contract.workspaceId == var.federated_product.workspace_id && output.shortcut_contract.storageAccountName == var.federated_product.storage_account_name &&
      azapi_resource.capacity[0].body.sku.name == "F4" && azapi_resource.capacity[0].body.properties.administration.members == ["owner@example.org"] && length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "Provider scopes, published output, F capacity or access boundaries have changed."
  }
}

run "reject_invalid_capacity_name" {
  command = plan
  variables {
    fabric_capacity = { name = "fabric-invalid", sku = "F2", administrator_upn = "owner@example.org" }
  }
  expect_failures = [var.fabric_capacity]
}

run "product_auditing_on_existing_capacity" {
  command = plan
  variables {
    federated_product = {
      storage_account_name  = "meshproductexample"
      workspace_id          = "00000000-0000-0000-0000-000000000011"
      identity_principal_id = "00000000-0000-0000-0000-000000000022"
      producer_group_id     = "00000000-0000-0000-0000-000000000033"
      publisher_subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000044/resourceGroups/rg-publisher/providers/Microsoft.Network/virtualNetworks/publisher/subnets/ingestion"
    }
  }
  assert {
    condition = (
      length(azapi_resource.capacity) == 0 &&
      azurerm_monitor_diagnostic_setting.product[0].target_resource_id == "${azapi_resource.product[0].id}/blobServices/default" &&
      toset(azurerm_monitor_diagnostic_setting.product[0].enabled_log[*].category) == toset(["StorageRead", "StorageWrite", "StorageDelete"])
    )
    error_message = "Publish on the existing capacity with blob-service diagnostics."
  }
}
