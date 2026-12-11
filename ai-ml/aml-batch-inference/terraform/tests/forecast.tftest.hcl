mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000003" }
  }
}
mock_provider "random" {}

variables {
  project_name = "test"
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

run "default_workspace" {
  command = plan
  assert {
    condition     = length(azurerm_machine_learning_datastore_datalake_gen2.forecast) == 0 && length(azurerm_role_assignment.forecast_compute) == 0
    error_message = "The baseline must not allocate order forecasting storage or grant compute access."
  }
}

run "forecast_stores" {
  command = plan
  variables {
    enable_order_forecast = true
  }
  assert {
    condition = (
      azurerm_machine_learning_datastore_datalake_gen2.forecast["ordersource"].name == "ordersource" &&
      azurerm_machine_learning_datastore_datalake_gen2.forecast["orderresults"].name == "orderresults" &&
      azurerm_role_assignment.forecast_compute["ordersource"].role_definition_name == "Storage Blob Data Reader" &&
      azurerm_role_assignment.forecast_compute["orderresults"].role_definition_name == "Storage Blob Data Contributor" &&
      alltrue([for c in azurerm_storage_container.forecast : c.container_access_type == "private"]) &&
      azurerm_machine_learning_compute_cluster.batch.identity[0].type == "SystemAssigned"
    )
    error_message = "The compute identity needs read-only inputs and separate writable model and score storage."
  }
}

run "without_optional_monitoring" {
  command = plan
  variables {
    enable_order_forecast = true
    enable_monitoring     = false
  }
  assert {
    condition     = length(azurerm_machine_learning_datastore_datalake_gen2.forecast) == 2 && length(azurerm_monitor_diagnostic_setting.aml) == 0
    error_message = "The jobs and stores must work without the optional diagnostic export."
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
