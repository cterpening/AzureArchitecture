mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000001", object_id = "00000000-0000-0000-0000-000000000002", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    override_during = plan
    defaults        = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001", subscription_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {
  mock_resource "random_string" {
    override_during = plan
    defaults        = { result = "aabbcc" }
  }
}
mock_provider "time" {}
mock_provider "tls" {}

variables {
  admin_password = "Synthetic-Only-VM-P@ssw0rd!"
}

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.vm_sgx.resource.body.properties.hardwareProfile.vmSize == "Standard_DC2s_v3" &&
      module.vm_sgx.resource.body.properties.storageProfile.imageReference.sku == "22_04-lts-gen2" &&
      module.vm_sgx.resource.body.properties.storageProfile.osDisk.managedDisk.storageAccountType == "Premium_LRS" &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "monitoring_off" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true

  }
  assert {
    condition = (
      module.vm_sgx.resource.body.properties.hardwareProfile.vmSize == "Standard_DC2s_v3" &&
      module.vm_sgx.resource.body.properties.storageProfile.imageReference.sku == "22_04-lts-gen2" &&
      module.vm_sgx.resource.body.properties.storageProfile.osDisk.managedDisk.storageAccountType == "Premium_LRS" &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}


run "controlled_research_export" {
  command = plan
  variables {
    research_export = jsondecode(file("../research/profile.example.json"))
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.research_export) == 1 &&
      length(jsondecode(azurerm_resource_group_template_deployment.research_export[0].template_content).variables.grants) == 9
    )
    error_message = "The approved research profile must contain distinct container-scoped roles."
  }
}

run "reject_shared_reviewer_and_publisher" {
  command = plan
  variables {
    research_export = merge(jsondecode(file("../research/profile.example.json")), {
      principals = merge(jsondecode(file("../research/profile.example.json")).principals, {
        publisher = jsondecode(file("../research/profile.example.json")).principals.reviewer
      })
    })
  }
  expect_failures = [var.research_export]
}

run "operator_profile" {
  command = plan
  variables {
    admin_password = null
    operator_access = {
      group_id             = "00000000-0000-0000-0000-000000000002"
      workspace_id         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-ops/providers/Microsoft.OperationalInsights/workspaces/pilot"
      bootstrap_public_key = trimspace(file("../../../scripts/fixtures/terraform-test.pub"))
    }
  }
  assert {
    condition     = length(azurerm_resource_group_template_deployment.operator) == 1 && length([for r in azurerm_network_security_group.operator[0].security_rule : r if r.access == "Allow" && r.source_address_prefix == "10.0.2.0/26" && r.destination_port_range == "22"]) == 1
    error_message = "Provision the secure management path and restrict SSH to its Bastion subnet."
  }
}
