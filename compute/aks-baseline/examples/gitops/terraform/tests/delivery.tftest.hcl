mock_provider "azurerm" {}

variables {
  cluster_id     = "/subscriptions/00000000-0000-4000-8000-000000000001/resourceGroups/rg-aks/providers/Microsoft.ContainerService/managedClusters/test-aks"
  repository_url = "https://example.org/platform/config.git"
}

run "two_namespaces" {
  command = plan
  assert {
    condition = (
      azurerm_kubernetes_cluster_extension.flux.extension_type == "microsoft.flux" &&
      azurerm_kubernetes_cluster_extension.flux.cluster_id == var.cluster_id &&
      length(azurerm_kubernetes_flux_configuration.delivery) == 2 &&
      alltrue([for stage, cfg in azurerm_kubernetes_flux_configuration.delivery :
        cfg.scope == "namespace" && cfg.namespace == "delivery-${stage}" && cfg.cluster_id == var.cluster_id &&
        cfg.continuous_reconciliation_enabled && one(cfg.git_repository).reference_value == var.branch &&
        one(cfg.git_repository).url == var.repository_url && one(cfg.kustomizations).garbage_collection_enabled &&
        one(cfg.kustomizations).path == "${var.configuration_path}/${stage}"
      ])
    )
    error_message = "Both namespaces must reconcile their own Git overlay on the selected AKS cluster."
  }
}
