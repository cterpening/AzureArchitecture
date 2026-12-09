locals {
  log_retention_days      = var.log_retention_days
  location                = var.location
  normalized_project_name = lower(replace(var.project_name, "-", ""))
  resource_suffix         = random_string.resource_suffix.result

  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Confidential"
      Solution           = "data-lake-with-azure-data-lake-storage"
    },
    var.tags
  )

  storage_account_name      = substr("st${local.normalized_project_name}${var.environment}${local.resource_suffix}", 0, 24)
  log_analytics_name        = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  application_insights_name = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  key_vault_name            = substr("kv-${var.project_name}-${var.environment}-${local.resource_suffix}", 0, 24)
}

resource "random_string" "resource_suffix" {
  length  = 5
  upper   = false
  special = false
}
