locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-ai-document-intelligence-${var.environment}"
  log_analytics_name  = "log-ai-document-intelligence-${var.environment}"
  identity_name       = "id-ai-document-intelligence-${var.environment}"

  suffix        = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name       = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  docintel_name = "docintel-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name  = "st${var.project_name}${var.environment}${local.suffix}"
  kv_name       = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name      = "log-${var.project_name}-${var.environment}-${local.suffix}"
  identity_name = "id-${var.project_name}-${var.environment}-${local.suffix}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}