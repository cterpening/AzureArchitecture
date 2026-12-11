mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      object_id       = "00000000-0000-0000-0000-000000000002"
      client_id       = "00000000-0000-0000-0000-000000000004"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

run "default_monitoring" {
  command = plan

  assert {
    condition     = one(azurerm_monitor_diagnostic_setting.main[0].enabled_metric).category == "AllMetrics"
    error_message = "Diagnostics must export the configured metric categories when monitoring is enabled."
  }

  assert {
    condition     = azurerm_key_vault.main.rbac_authorization_enabled
    error_message = "The vault must preserve Azure RBAC."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 1
    error_message = "Unexpected Log Analytics workspace plan for default_monitoring."
  }
}

run "monitoring_opt_out" {
  command = plan
  variables { enable_monitoring = false }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0
    error_message = "Disabling monitoring must remove the diagnostic settings."
  }

  assert {
    condition     = length(azurerm_log_analytics_workspace.main) == 0
    error_message = "Unexpected Log Analytics workspace plan for monitoring_opt_out."
  }
}

run "reconcile_external_certificate" {
  command = plan
  variables {
    certificate_expiry_webhook_url = "https://automation.example.net/webhooks/local-test"
    certificate_lifecycle = {
      launcherUri      = "https://artifacts.example.net/v1/runbook.ps1"
      launcherSha256   = "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
      scheduleStartUtc = "2027-01-01T09:15:00Z"
      activate         = true
      endpointSubnetId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/certs/subnets/endpoints"
      privateDnsZoneId = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"
      certificate = {
        certificateName = "portal-tls"
        dnsName         = "portal.example.net"
        authority       = "ca01\\Example CA"
        template        = "ServerTLS"
        trustedRootPem  = "C:\\certlc\\root.pem"
        renewDays       = 30
      }
    }
  }
  assert {
    condition = (
      length(azurerm_resource_group_template_deployment.certificate_lifecycle) == 1 &&
      jsondecode(azurerm_resource_group_template_deployment.certificate_lifecycle[0].template_content).parameters.expiryWebhookUrl.type == "securestring" &&
      can(regex("certificate-workers", azurerm_resource_group_template_deployment.certificate_lifecycle[0].template_content))
    )
    error_message = "The certificate profile must configure private hybrid execution and a protected expiry trigger."
  }
}
