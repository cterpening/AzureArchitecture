mock_provider "azurerm" {}
mock_provider "azapi" {}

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
      one(azurerm_virtual_network.main.address_space) == "10.0.0.0/16" &&
      azurerm_redhat_openshift_cluster.main.network_profile[0].pod_cidr == "10.128.0.0/14" &&
      azurerm_redhat_openshift_cluster.main.network_profile[0].service_cidr == "172.30.0.0/16" &&
      !azurerm_subnet.master.private_link_service_network_policies_enabled &&
      azurerm_redhat_openshift_cluster.main.worker_profile[0].node_count == 3 &&
      azurerm_redhat_openshift_cluster.main.worker_profile[0].vm_size == "Standard_D4s_v3" &&
      azurerm_redhat_openshift_cluster.main.cluster_profile[0].version == var.openshift_version &&
      azurerm_redhat_openshift_cluster.main.service_principal[0].client_id == var.service_principal_client_id &&
      azurerm_redhat_openshift_cluster.main.service_principal[0].client_secret == var.service_principal_client_secret
    )
    error_message = "Use the supplied region-specific release and cluster principal."
  }
}

run "maximo_initial_worker_profile" {
  command = plan
  variables {
    worker_count   = 6
    worker_vm_size = "Standard_D8s_v5"
  }
  assert {
    condition = (
      azurerm_redhat_openshift_cluster.main.worker_profile[0].node_count == 6 &&
      azurerm_redhat_openshift_cluster.main.worker_profile[0].vm_size == "Standard_D8s_v5"
    )
    error_message = "Use the selected initial worker count and size."
  }
}

run "reject_too_many_initial_workers" {
  command = plan
  variables { worker_count = 51 }
  expect_failures = [var.worker_count]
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
