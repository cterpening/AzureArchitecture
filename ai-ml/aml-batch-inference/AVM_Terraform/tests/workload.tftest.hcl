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

run "private_scoring_router" {
  command = plan
  variables {
    online_inference = {
      cluster_resource_group = "rg-stage"
      cluster_name           = "aks-stage"
      private_fqdn           = "score.stage.example.org"
      tls_secret             = "inference-tls"
    }
  }
  override_data {
    target          = data.azurerm_kubernetes_cluster.scoring[0]
    override_during = plan
    values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-stage/providers/Microsoft.ContainerService/managedClusters/aks-stage" }
  }
  assert {
    condition = (azurerm_kubernetes_cluster_extension.scoring[0].extension_type == "Microsoft.AzureML.Kubernetes" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["enableInference"] == "True" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["enableTraining"] == "False" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["internalLoadBalancerProvider"] == "azure" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["inferenceRouterServiceType"] == "loadBalancer" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["allowInsecureConnections"] == "False" &&
      azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["sslCname"] == var.online_inference.private_fqdn &&
    azurerm_kubernetes_cluster_extension.scoring[0].configuration_settings["sslSecret"] == var.online_inference.tls_secret)
    error_message = "Promoted models must use the internal TLS inference router."
  }
}

run "default_workload" {
  command = plan
  assert {
    condition     = module.ml_main.workspace.name == local.aml_name
    error_message = "The ml_main module must preserve the starter workload configuration."
  }
}

run "monitoring_disabled" {
  command = plan
  variables {
    enable_monitoring    = false
    enable_avm_telemetry = true
  }
  assert {
    condition     = module.ml_main.workspace.name == local.aml_name
    error_message = "The ml_main module must preserve the starter workload configuration."
  }
}

run "video_analysis_stores" {
  command = plan
  variables {
    enable_video_analysis = true
  }
  assert {
    condition = (
      toset(keys(azurerm_machine_learning_datastore_datalake_gen2.forecast)) == toset(["videosource", "videoresults"]) &&
      azurerm_storage_container.forecast["videosource"].container_access_type == "private" &&
      azurerm_storage_container.forecast["videoresults"].container_access_type == "private" &&
      azurerm_role_assignment.forecast_compute["videosource"].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.forecast_compute["videoresults"].role_definition_name == "Storage Blob Data Contributor"
    )
    error_message = "The batch cluster must read private videos and write predictions to a separate results store."
  }
}
