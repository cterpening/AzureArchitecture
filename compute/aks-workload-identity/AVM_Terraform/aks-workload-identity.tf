# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "rg" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

module "cluster_aks" {
  source  = "Azure/avm-res-containerservice-managedcluster/azurerm"
  version = "0.9.0"

  name               = "aks-${local.prefix}"
  location           = local.location
  dns_prefix         = "aks-wi-${var.environment}"
  kubernetes_version = var.kubernetes_version
  tags               = local.tags
  parent_id          = azurerm_resource_group.rg.id
  default_agent_pool = {
    name     = "system"
    vm_size  = "Standard_D2s_v3"
    count_of = 2
    upgrade_settings = {
      max_surge = "10%"
    }
  }
  network_profile = {
    network_plugin    = "azure"
    load_balancer_sku = "standard"
  }
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = []
  }
  enable_rbac = true
  oidc_issuer_profile = {
    enabled = true
  }
  security_profile = {
    workload_identity = {
      enabled = true
    }
  }
  addon_profile_oms_agent = var.enable_monitoring ? { enabled = true, config = { log_analytics_workspace_resource_id = azurerm_log_analytics_workspace.law[0].id } } : null
  enable_telemetry        = var.enable_avm_telemetry
}

resource "azurerm_key_vault" "kv" {
  name                       = "kv-${local.prefix}"
  location                   = local.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false
  enable_rbac_authorization  = true
  tags                       = local.tags
}

resource "azurerm_federated_identity_credential" "workload_fic" {
  name                = "fic-${local.prefix}-workload"
  resource_group_name = azurerm_resource_group.rg.name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = module.cluster_aks.oidc_issuer_profile_issuer_url
  parent_id           = azurerm_user_assigned_identity.workload.id
  subject             = "system:serviceaccount:default:workload-sa"
}

resource "azurerm_role_assignment" "kv_secrets_user" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
}
