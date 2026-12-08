locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-management-groups-${var.environment}"
  log_analytics_name  = "log-management-groups-${var.environment}"
  identity_name       = "id-management-groups-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "management-groups"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }
}
locals {
  decommissioned_name = "mg-${var.workload}-decommissioned"
  platform_mg_name    = "mg-${var.workload}-platform"
  sandbox_mg_name     = "mg-${var.workload}-sandbox"
  workloads_mg_name   = "mg-${var.workload}-workloads"
}
