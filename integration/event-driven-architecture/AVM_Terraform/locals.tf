# Data source for current client configuration
data "azurerm_client_config" "current" {}

# Random suffix for unique resource names
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  resource_suffix    = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result
  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Internal"
    },
    var.tags
  )
}
