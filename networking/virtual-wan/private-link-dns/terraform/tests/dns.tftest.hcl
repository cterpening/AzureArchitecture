mock_provider "azurerm" {}

run "single_region_private_endpoint" {
  command = plan
  variables {
    topology = merge(jsondecode(file("../topology.example.json")), {
      regions = { east = jsondecode(file("../topology.example.json")).regions.east }
    })
  }
  assert {
    condition     = length(azurerm_resource_group_template_deployment.region) == 1 && azurerm_private_dns_zone.blob.name == "privatelink.blob.core.windows.net" && output.branch_forwarders["east"] == "10.41.1.4"
    error_message = "The single region must have its own forwarding address and use the private Blob zone."
  }
}

run "two_regional_extensions" {
  command = plan
  variables { topology = jsondecode(file("../topology.example.json")) }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.region) == 2 && azurerm_virtual_wan.main.type == "Standard" &&
      output.branch_forwarders["east"] != output.branch_forwarders["west"]
    )
    error_message = "Each workload region must connect to the shared WAN with a different resolver endpoint."
  }
  assert {
    condition = alltrue([for region in keys(var.topology.regions) :
      azurerm_role_assignment.probe[region].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.probe[region].principal_type == "ServicePrincipal" &&
      one(azurerm_monitor_diagnostic_setting.blob_reads[region].enabled_log).category == "StorageRead"
    ])
    error_message = "Every regional account needs scoped probe access and read diagnostics."
  }
}

run "reject_forwarding_loop" {
  command = plan
  variables { topology = merge(jsondecode(file("../topology.example.json")), { branchDomain = "blob.core.windows.net." }) }
  expect_failures = [var.topology]
}

run "reject_parent_of_blob_forwarder" {
  command = plan
  variables { topology = merge(jsondecode(file("../topology.example.json")), { branchDomain = "core.windows.net." }) }
  expect_failures = [var.topology]
}

run "reject_child_of_blob_forwarder" {
  command = plan
  variables { topology = merge(jsondecode(file("../topology.example.json")), { branchDomain = "corp.blob.core.windows.net." }) }
  expect_failures = [var.topology]
}
