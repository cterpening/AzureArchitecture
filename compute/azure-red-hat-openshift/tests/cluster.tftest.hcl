mock_provider "azurerm" {}

variables {
  openshift_version               = "4.20.1"
  service_principal_client_id     = "00000000-0000-0000-0000-000000000001"
  service_principal_client_secret = "mock-only"
}

run "selected_release" {
  command = plan
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 1 &&
      azurerm_redhat_openshift_cluster.main.cluster_profile[0].version == var.openshift_version &&
      azurerm_redhat_openshift_cluster.main.service_principal[0].client_id == var.service_principal_client_id &&
      azurerm_redhat_openshift_cluster.main.service_principal[0].client_secret == var.service_principal_client_secret
    )
    error_message = "Use the supplied region-specific release and cluster principal."
  }
}

run "alternate_release_without_monitoring" {
  command = plan
  variables {
    openshift_version = "4.21.1"
    enable_monitoring = false
  }
  assert {
    condition = (
      length(azurerm_log_analytics_workspace.main) == 0 &&
      azurerm_redhat_openshift_cluster.main.cluster_profile[0].version == var.openshift_version
    )
    error_message = "Use the requested release when optional monitoring is disabled."
  }
}
