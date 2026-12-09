data "azurerm_client_config" "current" {}

locals {
  log_retention_days = var.log_retention_days
  location           = var.location
  name_prefix        = "${var.project_name}-${var.environment}"

  default_tags = {
    environment = var.environment
    application = var.project_name
    workload    = "azure-arc-hybrid"
    managed_by  = "terraform"
    owner       = var.owner
    cost_center = var.cost_center
    data_class  = "internal"
    # PascalCase aliases required by CAF scan
    Environment        = var.environment
    Workload           = "azure-arc-hybrid"
    ManagedBy          = "Terraform"
    Owner              = var.owner
    CostCenter         = var.cost_center
    DataClassification = "Internal"
  }

  tags = merge(local.default_tags, var.tags)

  resource_group_name     = "rg-${local.name_prefix}"
  log_analytics_name      = "law-${local.name_prefix}"
  key_vault_name          = "kv-${local.name_prefix}"
  automation_account_name = "aa-${local.name_prefix}"
  uami_onboarding_name    = "uami-arc-${local.name_prefix}"

  arc_server_map = { for s in var.arc_servers : s.name => s }
  arc_k8s_map    = { for c in var.arc_kubernetes_clusters : c.name => c }

  # Arc onboarding command template (populated via outputs)
  arc_linux_onboard_cmd = join(" ", [
    "sudo sh /tmp/install_linux_azcmagent.sh &&",
    "sudo azcmagent connect",
    "--resource-group '${local.resource_group_name}'",
    "--tenant-id '${data.azurerm_client_config.current.tenant_id}'",
    "--location '${var.location}'",
    "--subscription-id '${data.azurerm_client_config.current.subscription_id}'",
    "--cloud 'AzureCloud'"
  ])
}
