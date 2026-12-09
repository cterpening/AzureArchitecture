locals {
  nexus_cluster_name = "nexus-cluster-${var.environment}"
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-operator-nexus-${var.environment}"
  log_analytics_name  = "log-azure-operator-nexus-${var.environment}"
  identity_name       = "id-azure-operator-nexus-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = var.workload
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = var.data_classification
  }
}