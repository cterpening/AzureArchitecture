locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-nat-gateway-secure-egress-${var.environment}"
  log_analytics_name  = "log-nat-gateway-secure-egress-${var.environment}"
  identity_name       = "id-nat-gateway-secure-egress-${var.environment}"

  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  original_flow_storage_name = "stflow${var.project_name}${local.resource_suffix}"
  flow_storage_name          = can(regex("^[a-z0-9]{3,24}$", local.original_flow_storage_name)) ? local.original_flow_storage_name : "stflow${substr(sha256(local.original_flow_storage_name), 0, 18)}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }, var.tags)
}
