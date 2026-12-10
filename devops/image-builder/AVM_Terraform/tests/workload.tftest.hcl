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

run "default_workload" {
  command = plan
  assert {
    condition = (
      module.image_template.name == local.template_name &&
      module.image_template.location == local.location &&
      length(jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources) == 0 &&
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
      module.image_template.name == local.template_name &&
      module.image_template.location == local.location &&
      length(jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0
    )
    error_message = "The workload configuration and monitoring must follow the selected inputs."
  }
}

run "deny_unapproved_vm_images" {
  command = plan
  variables {
    approved_image_versions = [{ major = 1, minor = 2, patch = 3 }]
    vm_image_policy_effect  = "Deny"
  }
  override_resource {
    target          = azurerm_shared_image.ubuntu
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev/providers/Microsoft.Compute/galleries/sigimgbuilderdev/images/ubuntu-22-04-lts" }
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).effect.value == "Deny" &&
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).allowedImageIds.value ==
      ["${azurerm_shared_image.ubuntu.id}/versions/1.2.3"]
    )
    error_message = "The AVM pilot must enforce the selected exact version of the starter image."
  }
}

run "gen2_build_and_policy" {
  command = plan
  variables {
    image_generation        = "V2"
    approved_image_versions = [{ major = 1, minor = 2, patch = 3 }]
  }
  assert {
    condition = (
      azurerm_shared_image.ubuntu.hyper_v_generation == "V1" &&
      azurerm_shared_image.ubuntu_gen2[0].hyper_v_generation == "V2" &&
      azurerm_shared_image.ubuntu_gen2[0].name == "ubuntu-22-04-lts-gen2" &&
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).allowedImageIds.value == ["${azurerm_shared_image.ubuntu_gen2[0].id}/versions/1.2.3"]
    )
    error_message = "The Gen2 build must retain the previous definition and approve only versions of the new definition."
  }
  override_resource {
    target          = azurerm_shared_image.ubuntu_gen2
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev/providers/Microsoft.Compute/galleries/sigimgbuilderdev/images/ubuntu-22-04-lts-gen2" }
  }
}
