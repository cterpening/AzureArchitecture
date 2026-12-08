# ---------------------------------------------------------------------------
# Key Vault — Certificate store for TLS Inspection CA
# ---------------------------------------------------------------------------

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "premium"
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  enable_rbac_authorization  = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = []
  }
}

# ---------------------------------------------------------------------------
# Key Vault Diagnostic Settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-kv-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = try(azurerm_log_analytics_workspace.main[0].id, null)

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# ---------------------------------------------------------------------------
# TLS CA Certificate (only provisioned when TLS inspection is enabled)
# A real deployment would import an existing enterprise CA certificate.
# This self-signed certificate is for demonstration/development purposes only.
# ---------------------------------------------------------------------------

resource "azurerm_key_vault_certificate" "tls_ca" {
  count        = (var.enable_tls_inspection && var.firewall_sku_tier == "Premium") ? 1 : 0
  name         = "ZeroTrustCA"
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.identity_kv_officer]

  certificate_policy {
    issuer_parameters {
      name = "Self"
    }

    key_properties {
      exportable = true
      key_size   = 4096
      key_type   = "RSA"
      reuse_key  = false
    }

    secret_properties {
      content_type = "application/x-pkcs12"
    }

    x509_certificate_properties {
      key_usage = [
        "cRLSign",
        "dataEncipherment",
        "digitalSignature",
        "keyAgreement",
        "keyCertSign",
        "keyEncipherment",
      ]

      subject            = "CN=ZeroTrustFirewallCA"
      validity_in_months = 12

      extended_key_usage = ["1.3.6.1.5.5.7.3.1"] # serverAuth

      subject_alternative_names {
        dns_names = []
      }
    }
  }
}
