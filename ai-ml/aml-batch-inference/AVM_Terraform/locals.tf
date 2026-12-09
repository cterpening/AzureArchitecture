locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-aml-batch-inference-${var.environment}"
  log_analytics_name  = "log-aml-batch-inference-${var.environment}"
  identity_name       = "id-aml-batch-inference-${var.environment}"

  suffix       = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  rg_name      = "rg-${var.project_name}-${var.environment}-${local.suffix}"
  aml_name     = "aml-${var.project_name}-${var.environment}-${local.suffix}"
  storage_name = "st${var.project_name}${local.suffix}"
  acr_name     = "acr${var.project_name}${local.suffix}"
  kv_name      = "kv-${var.project_name}-${var.environment}-${local.suffix}"
  log_name     = "log-${var.project_name}-${var.environment}-${local.suffix}"
  appi_name    = "appi-${var.project_name}-${var.environment}-${local.suffix}"
  compute_name = "cpu-batch-${var.project_name}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }
}
