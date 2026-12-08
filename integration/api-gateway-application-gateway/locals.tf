locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # Naming convention: {project}-{environment}-{resource}
  resource_prefix = "${var.project_name}-${var.environment}"

  # Common tags applied to all resources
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

  # Key Vault name must be globally unique and 3-24 chars
  key_vault_name = "${local.resource_prefix}-kv-${random_string.suffix.result}"

  # Application Gateway name
  app_gateway_name = "${local.resource_prefix}-appgw"

  # API Management service name
  apim_name = "${local.resource_prefix}-apim"

  # Log Analytics workspace name
  log_analytics_name = "${local.resource_prefix}-law"

  # Application Insights name
  app_insights_name = "${local.resource_prefix}-ai"
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}
