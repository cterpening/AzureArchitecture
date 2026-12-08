locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-resource-graph-${var.environment}"
  log_analytics_name  = "log-resource-graph-${var.environment}"
  identity_name       = "id-resource-graph-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "resource-graph"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  shared_query_name = "query-${var.workload}-${var.environment}"
}
