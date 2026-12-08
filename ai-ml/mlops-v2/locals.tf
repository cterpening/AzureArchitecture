resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  resource_suffix    = random_string.suffix.result

  resource_group_name  = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  aml_workspace_name   = "mlw-${var.project_name}-${var.environment}-${local.resource_suffix}"
  storage_account_name = "st${replace(var.project_name, "-", "")}${var.environment}${local.resource_suffix}"
  acr_name             = "acr${replace(var.project_name, "-", "")}${var.environment}${local.resource_suffix}"
  key_vault_name       = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_insights_name    = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name   = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Confidential"
    },
    var.tags
  )
}
