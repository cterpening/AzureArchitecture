# Generate random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = random_string.suffix.result
  resource_group_name = var.resource_group_name != "" ? var.resource_group_name : "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"

  # Resource names
  eventhub_namespace_name = "evhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_name           = "evh-events-${var.environment}"
  storage_account_name    = "st${replace(var.project_name, "-", "")}${var.environment}${local.resource_suffix}"
  function_app_name       = "func-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_service_plan_name   = "asp-${var.project_name}-${var.environment}-${local.resource_suffix}"
  app_insights_name       = "appi-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name      = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Internal"
    },
    var.tags
  )
}
