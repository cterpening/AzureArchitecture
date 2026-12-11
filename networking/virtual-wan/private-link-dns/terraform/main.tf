terraform {
  required_version = ">= 1.11.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "name" {
  description = "Deployment name, shared by the regional Private Link DNS resources."
  type        = string
  default     = "vwan-private-dns"
}

variable "location" {
  type    = string
  default = "eastus2"
}

variable "topology" {
  description = "Routable branch DNS and one or two Azure regions, each with an independent endpoint and a DNS hub extension."
  type = object({
    regions = map(object({
      location       = string, hubCidr = string, extensionCidr = string, inboundSubnet = string, inboundIp = string, outboundSubnet = string
      operationsCidr = string, operationsSubnet = string, workloadCidr = string, clientSubnet = string, endpointSubnet = string, endpointIp = string, storageAccount = string
    }))
    branchDomain = string, branchDns = list(string), branchCidr = string
  })
  validation {
    condition = (
      length(var.topology.regions) >= 1 && length(var.topology.regions) <= 2 &&
      length(distinct([for r in values(var.topology.regions) : lower(r.storageAccount)])) == length(var.topology.regions) &&
      length(distinct([for r in values(var.topology.regions) : lower(r.location)])) == length(var.topology.regions) &&
      endswith(var.topology.branchDomain, ".") && trim(var.topology.branchDomain, ".") != "" &&
      !endswith(".${lower(var.topology.branchDomain)}", ".blob.core.windows.net.") &&
      !endswith(".blob.core.windows.net.", ".${lower(var.topology.branchDomain)}") &&
      alltrue([for r in values(var.topology.regions) : can(regex("^[a-z0-9]{3,24}$", r.storageAccount))]) &&
      length(var.topology.branchDns) > 0
    )
    error_message = "Use distinct regions and Blob account names, at least one branch DNS server, and a fully-qualified branch domain separate from Azure Blob."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

locals {
  tags = merge({
    Environment = "dev", Workload = "private-link-dns", ManagedBy = "Terraform"
    Owner       = "network-team", CostCenter = "unassigned", DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.name}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_wan" "main" {
  name                = var.name
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  type                = "Standard"
  tags                = local.tags
}

resource "azurerm_private_dns_zone" "blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_resource_group_template_deployment" "region" {
  for_each            = var.topology.regions
  name                = "dns-${each.key}"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../regional.json")
  parameters_content = jsonencode({
    regional     = { value = each.value }
    prefix       = { value = "${var.name}-${each.key}" }
    wanId        = { value = azurerm_virtual_wan.main.id }
    blobZoneId   = { value = azurerm_private_dns_zone.blob.id }
    branchDomain = { value = var.topology.branchDomain }
    branchDns    = { value = var.topology.branchDns }
    clientCidrs  = { value = concat([var.topology.branchCidr], flatten([for regional in values(var.topology.regions) : [regional.workloadCidr, regional.operationsCidr]])) }
    blobAccounts = { value = [for regional in values(var.topology.regions) : "${regional.storageAccount}.blob.core.windows.net"] }
    inboundIps   = { value = [for regional in values(var.topology.regions) : regional.inboundIp] }
    tags         = { value = local.tags }
  })
}

output "branch_forwarders" {
  description = "Regional resolver inbound addresses for the branch's blob.core.windows.net conditional forwarder."
  value       = { for name, region in var.topology.regions : name => region.inboundIp }
}
