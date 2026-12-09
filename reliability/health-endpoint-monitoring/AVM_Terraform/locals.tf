locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  name_prefix        = "${var.workload}-${var.environment}-${random_string.suffix.result}"

  common_tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}
