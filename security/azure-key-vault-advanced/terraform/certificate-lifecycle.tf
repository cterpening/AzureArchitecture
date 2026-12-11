variable "certificate_lifecycle" {
  description = "Optional Windows hybrid worker certificate lifecycle. The example JSON provides the input keys."
  type = object({
    launcherUri      = string
    launcherSha256   = string
    scheduleStartUtc = string
    activate         = bool
    endpointSubnetId = string
    privateDnsZoneId = string
    certificate = object({
      certificateName = string
      dnsName         = string
      renewDays       = number
      authority       = string
      template        = string
      trustedRootPem  = string
    })
  })
  default = null
  validation {
    condition = var.certificate_lifecycle == null ? true : (
      startswith(var.certificate_lifecycle.launcherUri, "https://") &&
      can(regex("^[A-Za-z0-9+/]{43}=$", var.certificate_lifecycle.launcherSha256)) &&
      can(regex("^[A-Za-z0-9-]{1,127}$", var.certificate_lifecycle.certificate.certificateName)) &&
      var.certificate_lifecycle.certificate.renewDays >= 1 && var.certificate_lifecycle.certificate.renewDays <= 90
    )
    error_message = "Provide a pinned HTTPS runbook, a valid certificate name and a renewal window from 1 to 90 days."
  }
}

variable "certificate_expiry_webhook_url" {
  description = "One-time URL from the Automation webhook for the hybrid renewal runbook."
  type        = string
  sensitive   = true
  default     = ""
}

resource "azurerm_resource_group_template_deployment" "certificate_lifecycle" {
  count               = var.certificate_lifecycle == null ? 0 : 1
  name                = "certificate-lifecycle"
  deployment_mode     = "Incremental"
  resource_group_name = azurerm_resource_group.main.name
  template_content    = file("${path.module}/../certificate-lifecycle/deployment.json")
  parameters_content = jsonencode({
    vaultId          = { value = azurerm_key_vault.main.id }
    vaultUri         = { value = azurerm_key_vault.main.vault_uri }
    location         = { value = local.location }
    tags             = { value = local.tags }
    worker           = { value = filebase64("${path.module}/../certificate-lifecycle/renew.py") }
    profile          = { value = var.certificate_lifecycle }
    expiryWebhookUrl = { value = var.certificate_expiry_webhook_url }
  })
}
