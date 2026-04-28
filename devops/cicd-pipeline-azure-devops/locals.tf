locals {
  # Common naming convention
  name_prefix = "${var.project_name}-${var.environment}"

  # Resource names
  resource_group_name   = "${local.name_prefix}-rg"
  app_service_plan_name = "${local.name_prefix}-asp"
  app_service_name      = "${local.name_prefix}-app-${random_string.unique.result}"
  sql_server_name       = "${local.name_prefix}-sql-${random_string.unique.result}"
  sql_database_name     = "${var.project_name}db"
  key_vault_name        = "${local.name_prefix}-kv-${random_string.unique.result}"
  storage_account_name  = replace("${local.name_prefix}st${random_string.unique.result}", "-", "")
  app_insights_name     = "${local.name_prefix}-ai"
  log_analytics_name    = "${local.name_prefix}-law"

  # Common tags
  common_tags = merge(
    var.tags,
    {
      Environment  = var.environment
      Project      = var.project_name
      ManagedBy    = "Terraform"
      Architecture = "CI/CD Pipeline"
      CostCenter   = var.cost_center
      DeployedBy   = "Azure DevOps"
    }
  )

  # Key Vault secrets
  sql_connection_string_secret_name     = "SqlConnectionString"
  app_insights_key_secret_name          = "ApplicationInsightsKey"
  storage_connection_string_secret_name = "StorageConnectionString"
}