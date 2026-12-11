terraform {
  required_version = ">= 1.11, < 2.0"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "= 5.16.0" }
  }
}

provider "azurerm" {
  features {}
}

variable "sites" {
  description = "Existing AD-connected ANF accounts, Premium pools and delegated subnets in a supported regional pair."
  type = object({
    primary = object({
      location = string, resource_group = string, account = string, pool = string, subnet_id = string
    })
    secondary = object({
      location = string, resource_group = string, account = string, pool = string, subnet_id = string
    })
  })
  validation {
    condition = (
      lower(var.sites.primary.location) != lower(var.sites.secondary.location) &&
      lower(var.sites.primary.subnet_id) != lower(var.sites.secondary.subnet_id)
    )
    error_message = "Cross-region replication requires separate regions and delegated subnets."
  }
}

variable "share_name" {
  type        = string
  description = "Base name for the paired SMB volumes and creation tokens."
  default     = "enterprise"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,39}$", var.share_name))
    error_message = "Use a base name of 1 to 40 lowercase letters, digits or hyphens beginning with a letter."
  }
}

variable "quota_gib" {
  type    = number
  default = 100
  validation {
    condition     = var.quota_gib >= 100 && floor(var.quota_gib) == var.quota_gib
    error_message = "Allocate at least 100 GiB in whole GiB to each volume."
  }
}

variable "replication_schedule" {
  type    = string
  default = "10minutes"
  validation {
    condition     = contains(["10minutes", "hourly", "daily"], var.replication_schedule)
    error_message = "Choose 10minutes, hourly or daily."
  }
}

variable "tags" {
  description = "Deployment-specific volume tags. Override the sample ownership and classification before deploying."
  type        = map(string)
  default     = {}
}

variable "log_analytics_workspace_id" {
  description = "Existing Log Analytics workspace for both volumes' exportable metrics. Omit to manage monitoring separately."
  type        = string
  default     = null
}

locals {
  tags = merge({
    Environment        = "dev"
    Workload           = var.share_name
    ManagedBy          = "Terraform"
    Owner              = "platform-team"
    CostCenter         = "CC-000"
    DataClassification = "Internal"
  }, var.tags)
}

resource "azurerm_netapp_volume" "primary" {
  name                = "${var.share_name}-primary"
  volume_path         = "${var.share_name}-primary"
  resource_group_name = var.sites.primary.resource_group
  account_name        = var.sites.primary.account
  pool_name           = var.sites.primary.pool
  location            = var.sites.primary.location
  subnet_id           = var.sites.primary.subnet_id
  service_level       = "Premium"
  network_features    = "Standard"
  protocols           = ["CIFS"]
  security_style      = "ntfs"
  storage_quota_in_gb = var.quota_gib
  tags                = local.tags
}

resource "azurerm_netapp_volume" "secondary" {
  name                = "${var.share_name}-secondary"
  volume_path         = "${var.share_name}-secondary"
  resource_group_name = var.sites.secondary.resource_group
  account_name        = var.sites.secondary.account
  pool_name           = var.sites.secondary.pool
  location            = var.sites.secondary.location
  subnet_id           = var.sites.secondary.subnet_id
  service_level       = "Premium"
  network_features    = "Standard"
  protocols           = ["CIFS"]
  security_style      = "ntfs"
  storage_quota_in_gb = var.quota_gib
  tags                = local.tags

  data_protection_replication {
    endpoint_type             = "dst"
    remote_volume_location    = azurerm_netapp_volume.primary.location
    remote_volume_resource_id = azurerm_netapp_volume.primary.id
    replication_frequency     = var.replication_schedule
  }
}

resource "azurerm_monitor_diagnostic_setting" "volume" {
  for_each = var.log_analytics_workspace_id == null ? {} : {
    primary   = azurerm_netapp_volume.primary.id
    secondary = azurerm_netapp_volume.secondary.id
  }

  name                       = "enterprise-share-volume-metrics"
  target_resource_id         = each.value
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_metric {
    category = "AllMetrics"
  }
}

output "volume_ids" {
  value = { primary = azurerm_netapp_volume.primary.id, secondary = azurerm_netapp_volume.secondary.id }
}
