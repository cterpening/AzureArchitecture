locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-azure-video-indexer-${var.environment}"
  log_analytics_name  = "log-azure-video-indexer-${var.environment}"
  identity_name       = "id-azure-video-indexer-${var.environment}"
  video_indexer_name  = "vi-${var.environment}"

  tags = {
    Environment        = var.environment
    Workload           = "videoindexer"
    ManagedBy          = "terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "internal"
  }
}
