locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-aks-dapr-microservices-${var.environment}"
  log_analytics_name  = "log-aks-dapr-microservices-${var.environment}"
  identity_name       = "id-aks-dapr-microservices-${var.environment}"

  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}

locals {
  kubelet_identity = azurerm_kubernetes_cluster.main.kubelet_identity[0]
}
