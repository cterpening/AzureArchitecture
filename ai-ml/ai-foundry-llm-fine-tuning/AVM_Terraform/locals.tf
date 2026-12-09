locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-ai-foundry-llm-fine-tuning-${var.environment}"
  log_analytics_name  = "log-ai-foundry-llm-fine-tuning-${var.environment}"
  identity_name       = "id-ai-foundry-llm-fine-tuning-${var.environment}"

  suffix           = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name          = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  hub_name         = "aihub-${var.project_name}-${var.environment}-${local.suffix}"
  project_name_res = "aiproj-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name     = "st${var.project_name}${local.suffix}"
  acr_name         = "acr${var.project_name}${local.suffix}"
  kv_name          = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name         = "log-${var.project_name}-${var.environment}-${local.suffix}"
  appi_name        = "appi-${var.project_name}-${var.environment}-${local.suffix}"
  openai_name      = "oai-${var.project_name}-${var.environment}-${local.suffix}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}
