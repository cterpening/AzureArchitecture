data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  resource_suffix    = random_string.suffix.result
  sap_sid_lower      = lower(var.sap_sid)

  resource_group_name = "rg-${var.project_name}-${var.environment}-${local.resource_suffix}"
  vnet_name           = "vnet-${var.project_name}-${var.environment}-${local.resource_suffix}"
  ppg_name            = "ppg-${var.project_name}-${var.environment}"
  avset_ascs_name     = "avset-ascs-${local.sap_sid_lower}-${var.environment}"
  avset_app_name      = "avset-app-${local.sap_sid_lower}-${var.environment}"
  avset_hana_name     = "avset-hana-${local.sap_sid_lower}-${var.environment}"
  ilb_ascs_name       = "ilb-ascs-${local.sap_sid_lower}-${var.environment}"
  ilb_hana_name       = "ilb-hana-${local.sap_sid_lower}-${var.environment}"
  key_vault_name      = "kv-${var.project_name}-${var.environment}-${local.resource_suffix}"
  log_analytics_name  = "log-${var.project_name}-${var.environment}-${local.resource_suffix}"
  anf_account_name    = "anf-${var.project_name}-${var.environment}-${local.resource_suffix}"
  anf_pool_name       = "pool-${var.project_name}-${var.environment}"

  # SAP probe ports (standard convention: 621xx for ASCS, 625xx for HANA)
  ascs_probe_port = 62100 + tonumber(var.sap_ascs_instance_num)
  hana_probe_port = local.hana_protected ? 62500 : 62503

  common_tags = merge(
    {
      Environment        = var.environment
      Workload           = var.project_name
      ManagedBy          = "Terraform"
      Owner              = "Platform-Team"
      CostCenter         = "Engineering"
      DataClassification = "Confidential"
    },
    var.tags
  )
}
