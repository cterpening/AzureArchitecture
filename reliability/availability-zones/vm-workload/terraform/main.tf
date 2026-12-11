terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.profile.workloadSubscription
}

variable "profile" {
  type = object({
    name                 = string
    workloadSubscription = string
    location             = string
    zones                = list(string)
    network              = object({ spoke = string, ingress = string, front = string, api = string, gatewayIp = string, backendIp = string, clientPrefix = string })
    publicHost           = string
    frontHost            = string
    apiHost              = string
    gatewaySecretUri     = string
    frontSecretUri       = string
    apiSecretUri         = string
    trustedRootBase64    = string
    adminSshKey          = string
    vmSize               = string
    frontImage           = string
    apiImage             = string
    tlsVaultId           = string
  })
  validation {
    condition = (
      length(distinct(var.profile.zones)) == length(var.profile.zones) && length(var.profile.zones) >= 2 &&
      alltrue([for zone in var.profile.zones : contains(["1", "2", "3"], zone)]) &&
      alltrue([for image in [var.profile.frontImage, var.profile.apiImage] : can(regex("(?i)/galleries/[^/]+/images/[^/]+/versions/[0-9]+\\.[0-9]+\\.[0-9]+$", image))]) &&
      alltrue([for uri in [var.profile.gatewaySecretUri, var.profile.frontSecretUri, var.profile.apiSecretUri] : can(regex("^https://${lower(element(reverse(split("/", var.profile.tlsVaultId)), 0))}\\.vault\\.azure\\.net/secrets/[A-Za-z0-9-]+$", lower(uri)))])
    )
    error_message = "Use two or three distinct availability zones, explicit gallery image versions and versionless secret URIs in the supplied vault."
  }
}

variable "platform" {
  description = "Existing hub, DNS, firewall, monitoring and inherited policy for the landing-zone profile."
  type = object({
    hubId = string, firewallIp = string, dnsServers = list(string), sharedWorkspaceId = string, policyAssignmentId = string
  })
  default = null
  validation {
    condition = var.platform == null ? true : (
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+$", var.platform.hubId)) &&
      length(var.platform.dnsServers) > 0 && can(cidrnetmask("${var.platform.firewallIp}/32")) &&
      can(regex("(?i)/providers/Microsoft.Authorization/policyAssignments/[^/]+$", var.platform.policyAssignmentId))
    )
    error_message = "Supply the platform hub, firewall address, DNS servers, workspace and policy assignment."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  tags      = merge({ Environment = "dev", Workload = "tiered-vm", ManagedBy = "Terraform", Owner = "application-team", CostCenter = "unassigned", DataClassification = "Internal" }, var.tags)
  secrets   = { gateway = var.profile.gatewaySecretUri, front = var.profile.frontSecretUri, api = var.profile.apiSecretUri }
  workspace = var.platform == null ? azurerm_log_analytics_workspace.workload[0].id : var.platform.sharedWorkspaceId
  guest_configs = { for tier in ["front", "api"] : tier => base64encode(replace(file("${path.module}/../guest/cloud-init.yaml"), "__CONFIG__", base64encode(jsonencode({
    tier        = tier, secret_uri = local.secrets[tier], client_id = azurerm_user_assigned_identity.tier[tier].client_id,
    upstream_ip = var.profile.network.backendIp, upstream_host = var.profile.apiHost, trusted_root = var.profile.trustedRootBase64
  })))) }
}

resource "azurerm_resource_group" "workload" {
  name     = "rg-${var.profile.name}"
  location = var.profile.location
  tags     = local.tags
}

resource "azurerm_user_assigned_identity" "tier" {
  for_each            = local.secrets
  name                = "${var.profile.name}-${each.key}-tls"
  location            = azurerm_resource_group.workload.location
  resource_group_name = azurerm_resource_group.workload.name
  tags                = local.tags
}

resource "azurerm_role_assignment" "read_certificate" {
  for_each             = local.secrets
  scope                = "${var.profile.tlsVaultId}/secrets/${element(reverse(split("/", each.value)), 0)}"
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.tier[each.key].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_log_analytics_workspace" "workload" {
  count               = var.platform == null ? 1 : 0
  name                = "${var.profile.name}-logs"
  resource_group_name = azurerm_resource_group.workload.name
  location            = azurerm_resource_group.workload.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_resource_group_template_deployment" "tiers" {
  name                = "${var.profile.name}-tiers"
  resource_group_name = azurerm_resource_group.workload.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../tiers.json")
  parameters_content = jsonencode({
    profile      = { value = var.profile }, platform = { value = jsondecode(var.platform == null ? "{}" : jsonencode(var.platform)) },
    identityIds  = { value = { for name, identity in azurerm_user_assigned_identity.tier : name => identity.id } },
    guestConfigs = { value = local.guest_configs }, tags = { value = local.tags }
  })
  depends_on = [azurerm_role_assignment.read_certificate]
}

resource "azurerm_monitor_diagnostic_setting" "gateway" {
  name                       = "workload-gateway"
  target_resource_id         = "${azurerm_resource_group.workload.id}/providers/Microsoft.Network/applicationGateways/${var.profile.name}-gateway"
  log_analytics_workspace_id = local.workspace
  enabled_log { category = "ApplicationGatewayAccessLog" }
  enabled_log { category = "ApplicationGatewayFirewallLog" }
  depends_on = [azurerm_resource_group_template_deployment.tiers]
}
