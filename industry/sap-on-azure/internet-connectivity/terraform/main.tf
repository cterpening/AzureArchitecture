terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "edge" {
  description = "Existing connectivity resources and private SAP endpoints. Use the real SAP support addresses and tenant-specific BTP hosts."
  type = object({
    name               = string, region = string, hub_resource_group = string, hub_vnet_name = string, waf_subnet = string,
    firewall_policy_id = string, firewall_public_ip = string, firewall_private_ip = string, secret_uri = string,
    secret_resource_id = string, hostname = string, dispatcher_ips = list(string),
    perimeter_vnet_id  = string, router_ip = string, connector_ip = string,
    vendor_networks    = list(string), sap_app_ips = list(string), btp_hosts = list(string),
    workspace_id       = string, rule_group_priority = number
  })
  validation {
    condition = (
      length(distinct(var.edge.dispatcher_ips)) >= 2 && var.edge.connector_ip != var.edge.router_ip &&
      length(var.edge.vendor_networks) > 0 && alltrue([for cidr in var.edge.vendor_networks : can(cidrhost(cidr, 0)) && try(tonumber(split("/", cidr)[1]) > 0, false)]) &&
      length(var.edge.btp_hosts) > 0 && alltrue([for host in concat(var.edge.btp_hosts, [var.edge.hostname]) : can(regex("^[a-z0-9][a-z0-9.-]+[.][a-z]{2,}$", host))]) &&
      length(var.edge.sap_app_ips) > 0 && alltrue([for ip in concat(var.edge.sap_app_ips, var.edge.dispatcher_ips, [var.edge.connector_ip, var.edge.router_ip, var.edge.firewall_public_ip, var.edge.firewall_private_ip]) : can(cidrhost("${ip}/32", 0))]) &&
      can(regex("^https://[a-z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+/?$", var.edge.secret_uri)) &&
      lower(trimsuffix(var.edge.secret_uri, "/")) == try("https://${lower(split("/", var.edge.secret_resource_id)[8])}.vault.azure.net/secrets/${lower(split("/", var.edge.secret_resource_id)[10])}", "") &&
      var.edge.rule_group_priority >= 100 && var.edge.rule_group_priority <= 65000
    )
    error_message = "Use at least two distinct dispatchers, explicit BTP hosts, restricted support prefixes, valid endpoint IPs and a matching versionless Key Vault secret."
  }
}
variable "backend_ca_der_base64" {
  description = "Base64 DER X.509 root certificate trusted for HTTPS from the gateway to the Web Dispatchers."
  type        = string
  validation {
    condition     = length(var.backend_ca_der_base64) > 100 && can(regex("^[a-zA-Z0-9+/]+=*$", var.backend_ca_der_base64))
    error_message = "Supply a base64-encoded DER root CA certificate."
  }
}
variable "tags" {
  type    = map(string)
  default = {}
}
locals {
  e = var.edge
  tags = merge({
    Environment        = "prod"
    Workload           = "SAPInternet"
    ManagedBy          = "Terraform"
    Owner              = "SAP Basis"
    CostCenter         = "EnterpriseApps"
    DataClassification = "Confidential"
  }, var.tags)
}
data "azurerm_subnet" "gateway" {
  name                 = local.e.waf_subnet
  virtual_network_name = local.e.hub_vnet_name
  resource_group_name  = local.e.hub_resource_group
}
