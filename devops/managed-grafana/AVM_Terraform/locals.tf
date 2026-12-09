locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-managed-grafana-${var.environment}"
  log_analytics_name  = "log-managed-grafana-${var.environment}"
  identity_name       = "id-managed-grafana-${var.environment}"

  resource_suffix = random_string.suffix.result
  common_tags = {
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
