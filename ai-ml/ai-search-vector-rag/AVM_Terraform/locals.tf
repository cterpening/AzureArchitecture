locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  # ---------------------------------------------------------------------------
  # CAF resource naming — change names here only, not in resource files
  # ---------------------------------------------------------------------------
  resource_group_name = "rg-ai-search-vector-rag-${var.environment}"
  log_analytics_name  = "log-ai-search-vector-rag-${var.environment}"
  identity_name       = "id-ai-search-vector-rag-${var.environment}"

  resource_suffix = var.resource_suffix != "" ? var.resource_suffix : random_string.suffix.result

  corpus_candidate = "stcorpus${var.project_name}${local.resource_suffix}"
  corpus_name      = length(local.corpus_candidate) <= 24 ? local.corpus_candidate : "stcorpus${substr(var.project_name, 0, 10)}${substr(local.resource_suffix, 0, 6)}"
  vault_candidate  = "kv-${var.project_name}-${local.resource_suffix}"
  vault_name       = length(local.vault_candidate) <= 24 ? local.vault_candidate : "kv-${var.project_name}-${substr(local.resource_suffix, 0, 8)}"

  common_tags = merge({
    Environment        = var.environment
    Workload           = var.project_name
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Confidential"
  }, var.tags)
}
