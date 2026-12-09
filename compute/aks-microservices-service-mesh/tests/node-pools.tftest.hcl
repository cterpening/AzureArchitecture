mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = { tenant_id = "00000000-0000-0000-0000-000000000001" }
  }
}
mock_provider "random" {}

variables {
  project_name    = "meshtest"
  istio_revisions = ["asm-1-28"]
}

run "managed_pool_and_mesh_revision" {
  command = plan
  plan_options { target = [azurerm_kubernetes_cluster.main, azurerm_log_analytics_workspace.main] }

  assert {
    condition = (
      azurerm_kubernetes_cluster.main.node_provisioning_profile[0].mode == "Manual" &&
      azurerm_kubernetes_cluster.main.node_provisioning_profile[0].default_node_pools == "None" &&
      azurerm_kubernetes_cluster.main.default_node_pool[0].auto_scaling_enabled == var.enable_auto_scaling &&
      azurerm_kubernetes_cluster.main.service_mesh_profile[0].revisions == var.istio_revisions &&
      length(azurerm_log_analytics_workspace.main) == 1
    )
    error_message = "AKS must retain the declared node pool, autoscaling policy, and selected Istio revision."
  }
}

run "without_mesh_or_monitoring" {
  command = plan
  plan_options { target = [azurerm_kubernetes_cluster.main, azurerm_log_analytics_workspace.main] }

  variables {
    service_mesh_mode = "None"
    istio_revisions   = []
    enable_monitoring = false
  }

  assert {
    condition     = length(azurerm_kubernetes_cluster.main.service_mesh_profile) == 0 && length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Disabling Istio and monitoring must omit both the mesh profile and the workspace."
  }
}
