locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-aks-azure-ai-foundry-${var.environment}"
  log_analytics_name  = "log-aks-azure-ai-foundry-${var.environment}"
  identity_name       = "id-aks-azure-ai-foundry-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "aks-azure-ai-foundry"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  acr_name         = "acr${var.project_name}${local.resource_suffix}"
  ai_services_name = "ai-${var.project_name}-${var.environment}-${local.resource_suffix}"
  aks_cluster_name = "aks-${var.project_name}-${var.environment}-${local.resource_suffix}"
  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }, var.tags)
  key_vault_name  = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  storage_name    = "st${var.project_name}${local.resource_suffix}"
  vnet_name       = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  kubelet_identity = azurerm_kubernetes_cluster.main.kubelet_identity[0]
}
