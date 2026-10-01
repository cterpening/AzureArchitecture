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