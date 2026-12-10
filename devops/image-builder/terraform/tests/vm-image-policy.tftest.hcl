mock_provider "azurerm" {}

override_resource {
  target          = azurerm_resource_group.main
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev" }
}

override_resource {
  target          = azurerm_shared_image.ubuntu
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev/providers/Microsoft.Compute/galleries/sigimgbuilderdev/images/ubuntu-22-04-lts" }
}

override_resource {
  target          = azurerm_user_assigned_identity.builder
  override_during = plan
  values = {
    id           = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-imgbuilder-dev"
    principal_id = "00000000-0000-4000-8000-000000000002"
  }
}

override_resource {
  target          = azurerm_shared_image.ubuntu_gen2
  override_during = plan
  values          = { id = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-imgbuilder-dev/providers/Microsoft.Compute/galleries/sigimgbuilderdev/images/ubuntu-22-04-lts-gen2" }
}

run "no_policy_by_default" {
  command = plan
  assert {
    condition = (
      length(azurerm_shared_image.ubuntu_gen2) == 0 && azurerm_shared_image.ubuntu.hyper_v_generation == "V1" &&
      jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources[0].properties.source.sku == "server-gen1" &&
      jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources[0].properties.distribute[0].galleryImageId == azurerm_shared_image.ubuntu.id
    )
    error_message = "The default must publish the Canonical Gen1 base to the existing V1 definition."
  }

  assert {
    condition     = length(azurerm_resource_group_policy_assignment.gallery_versions) == 0 && length(azurerm_policy_definition.gallery_versions) == 0
    error_message = "The default must not add a policy or assignment."
  }
}

run "one_version_defaults_to_audit" {
  command = plan
  variables {
    approved_image_versions = [{ major = 1, minor = 2, patch = 3 }]
  }
  assert {
    condition = (
      azurerm_resource_group_policy_assignment.gallery_versions[0].resource_group_id == azurerm_resource_group.main.id &&
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).effect.value == "Audit" &&
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).allowedImageIds.value == ["${azurerm_shared_image.ubuntu.id}/versions/1.2.3"] &&
      jsondecode(azurerm_policy_definition.gallery_versions[0].policy_rule) == jsondecode(file("${path.module}/gallery-policy.json")).policyRule
    )
    error_message = "The pilot must audit the actual approved version in the starter's resource group."
  }
}

run "deny_with_two_versions" {
  command = plan
  variables {
    approved_image_versions = [{ major = 1, minor = 2, patch = 3 }, { major = 1, minor = 2, patch = 4 }]
    vm_image_policy_effect  = "Deny"
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).effect.value == "Deny" &&
      jsondecode(azurerm_resource_group_policy_assignment.gallery_versions[0].parameters).allowedImageIds.value ==
      ["${azurerm_shared_image.ubuntu.id}/versions/1.2.3", "${azurerm_shared_image.ubuntu.id}/versions/1.2.4"]
    )
    error_message = "Deny must preserve the explicit old and new release versions during rollout."
  }
}

run "reject_invalid_version" {
  command = plan
  variables {
    approved_image_versions = [{ major = 1, minor = -1, patch = 3 }]
  }
  expect_failures = [var.approved_image_versions]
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
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources[0].properties.source.sku == "server" &&
      jsondecode(azurerm_resource_group_template_deployment.image_template.template_content).resources[0].properties.distribute[0].galleryImageId == azurerm_shared_image.ubuntu_gen2[0].id
    )
    error_message = "The native template must publish the Gen2 source to its matching gallery definition."
  }
}
