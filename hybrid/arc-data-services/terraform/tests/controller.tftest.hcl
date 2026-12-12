mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      subscription_id = "11111111-1111-1111-1111-111111111111"
    }
  }
}

variables {
  location           = "eastus2"
  custom_location_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test-arc/providers/Microsoft.ExtendedLocation/customLocations/test-location"
  controller_profile = jsondecode(file("../tests/fixtures/control.json"))
  controller_image = {
    registry        = "registry.example.invalid"
    repository      = "test/arcdata"
    imageTag        = "fixture-only"
    imagePullPolicy = "Always"
  }
  log_retention_days = 45
}

run "direct_controller" {
  command = plan
  assert {
    condition = (
      output.recovery_site.subscription == "11111111-1111-1111-1111-111111111111" &&
      output.recovery_site.resourceGroup == "test-arc" &&
      output.recovery_site.customLocation == var.custom_location_id &&
      output.recovery_site.controller == local.controller_name
    )
    error_message = "The recovery workflow must target this controller and custom location."
  }
  assert {
    condition = (
      azurerm_resource_group_template_deployment.arc_data_controller.resource_group_name == "test-arc" &&
      jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.template_content).resources[0].apiVersion == "2026-01-01" &&
      jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.template_content).resources[0].extendedLocation.name == "[parameters('customLocationId')]" &&
      jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.template_content).resources[0].properties.k8sRaw.metadata.namespace == "[reference(parameters('customLocationId'), '2021-08-15').namespace]"
    )
    error_message = "The controller must deploy in the custom location's group with the stable ARM and a bound extended location."
  }
  assert {
    condition = (
      jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.parameters_content).customLocationId.value == var.custom_location_id &&
      local.controller_spec.settings.azure.connectionMode == "direct" &&
      local.controller_spec.settings.azure.autoUploadMetrics == "true" &&
      local.controller_spec.settings.azure.autoUploadLogs == "true" &&
      local.controller_spec.settings.controller["logs.rotation.days"] == "4" &&
      local.controller_spec.settings.controller.displayName == local.controller_name &&
      local.controller_spec.settings.azure.subscription == data.azurerm_client_config.current.subscription_id &&
      local.controller_spec.docker == var.controller_image &&
      local.controller_spec.storage.logs.className == "test-logs" &&
      local.controller_spec.services[0].port == 30080 &&
      local.controller_spec.security.allowDumps == false
    )
    error_message = "Preserve the actual profile alongside direct-mode registration, image and upload settings."
  }
  assert {
    condition = (
      azurerm_log_analytics_workspace.main[0].retention_in_days == 45 &&
      strcontains(jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.template_content).resources[0].properties.logAnalyticsWorkspaceConfig.primaryKey, "listKeys(")
    )
    error_message = "Use the workspace retention input and resolve its upload key at deployment."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring = false
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      local.controller_spec.settings.azure.autoUploadLogs == "false" &&
      local.controller_spec.settings.azure.autoUploadMetrics == "false" &&
      !can(jsondecode(azurerm_resource_group_template_deployment.arc_data_controller.template_content).resources[0].properties.logAnalyticsWorkspaceConfig)
    )
    error_message = "Disabling monitoring must omit the workspace, workspace secrets and uploads."
  }
}

run "invalid_location_id" {
  command = plan
  variables {
    custom_location_id = "short-name"
  }
  expect_failures = [var.custom_location_id]
}

run "wrong_subscription" {
  command = plan
  variables {
    custom_location_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/test-arc/providers/Microsoft.ExtendedLocation/customLocations/test-location"
  }
  expect_failures = [azurerm_resource_group_template_deployment.arc_data_controller]
}

run "reject_indirect_profile" {
  command = plan
  variables {
    controller_profile = jsondecode(replace(file("../tests/fixtures/control.json"), "\"autoUploadLogs\":", "\"connectionMode\": \"indirect\", \"autoUploadLogs\":"))
  }
  expect_failures = [var.controller_profile]
}

run "reject_blank_storage" {
  command = plan
  variables {
    controller_profile = jsondecode(replace(file("../tests/fixtures/control.json"), "test-data", ""))
  }
  expect_failures = [var.controller_profile]
}

run "reject_unpinned_image" {
  command = plan
  variables {
    controller_image = {
      registry = "registry.example.invalid", repository = "test/arcdata", imageTag = "latest", imagePullPolicy = "Always"
    }
  }
  expect_failures = [var.controller_image]
}
