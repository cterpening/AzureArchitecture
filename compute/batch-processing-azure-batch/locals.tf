locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # Resource naming
  resource_suffix = "${var.project_name}-${var.environment}"

  # Resource names
  resource_group_name     = "rg-${local.resource_suffix}"
  batch_account_name      = "batch${replace(local.resource_suffix, "-", "")}${random_string.unique.result}"
  storage_account_name    = "st${replace(local.resource_suffix, "-", "")}${random_string.unique.result}"
  key_vault_name          = "kv-${local.resource_suffix}-${random_string.unique.result}"
  vnet_name               = "vnet-${local.resource_suffix}"
  batch_subnet_name       = "snet-batch"
  nsg_name                = "nsg-batch-${var.environment}"
  log_analytics_name      = "log-${local.resource_suffix}"
  app_insights_name       = "appi-${local.resource_suffix}"
  container_registry_name = "cr${replace(local.resource_suffix, "-", "")}${random_string.unique.result}"

  # Batch pool names
  batch_pool_name = "pool-${var.project_name}-${var.environment}"

  # Common tags
  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Internal"
      Solution           = "BatchProcessing"
    },
    var.tags
  )

  # Auto-scale formula
  autoscale_formula = var.enable_auto_scale ? templatefile("${path.module}/autoscale-formula.txt", {
    min_nodes = var.batch_pool_node_count_min
    max_nodes = var.batch_pool_node_count_max
  }) : null

  # Storage containers
  storage_containers = [
    "input",
    "output",
    "packages",
    "logs"
  ]

  # Diagnostic log categories
  batch_log_categories = var.enable_diagnostic_settings ? var.diagnostic_log_categories : []

  # Network configuration
  enable_network_isolation = var.enable_vnet_integration

  # Container configuration
  enable_containers = var.enable_container_registry
}

# Generate unique suffix for globally unique names
resource "random_string" "unique" {
  length  = 6
  special = false
  upper   = false
}