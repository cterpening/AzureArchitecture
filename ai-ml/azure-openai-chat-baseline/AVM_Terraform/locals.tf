locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # Common naming convention
  name_prefix = "${var.project_name}-${var.environment}"

  # Resource names
  resource_group_name   = "rg-${var.project_name}-${var.environment}"
  openai_name           = "oai-${var.project_name}-${var.environment}-${random_string.unique.result}"
  search_name           = "srch-${var.project_name}-${var.environment}-${random_string.unique.result}"
  cosmos_name           = "cosmos-${var.project_name}-${var.environment}-${random_string.unique.result}"
  storage_name          = lower(replace("st${var.project_name}${var.environment}${random_string.unique.result}", "-", ""))
  key_vault_name        = "kv-${var.project_name}-${var.environment}-${random_string.unique.result}"
  app_service_plan_name = "asp-${var.project_name}-${var.environment}"
  app_service_name      = "app-${var.project_name}-${var.environment}-${random_string.unique.result}"
  app_insights_name     = "appi-${var.project_name}-${var.environment}"
  log_analytics_name    = "law-${var.project_name}-${var.environment}"
  content_safety_name   = "cs-${var.project_name}-${var.environment}-${random_string.unique.result}"
  vnet_name             = "vnet-${var.project_name}-${var.environment}"

  # Common tags
  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = var.cost_center
      DataClassification = "Confidential"
      Architecture       = "Azure OpenAI Chat Baseline"
      Solution           = "AI Chat Application"
    },
    var.tags
  )
}
