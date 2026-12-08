locals {
  log_retention_days  = var.log_retention_days
  location            = var.location
  resource_suffix     = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  dt_name             = "dt-${var.project_name}-${var.environment}-${local.resource_suffix}"
  iothub_name         = "iot-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_ns_name    = "evhns-${var.project_name}-${var.environment}-${local.resource_suffix}"
  eventhub_name       = "evh-digitaltwins-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  tsi_name            = "tsi-${var.project_name}-${var.environment}-${local.resource_suffix}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}