variable "teamcenter_fsc" {
  description = "Optional private Windows Teamcenter FSC file volume and same-region replica in an existing AD-connected ANF account."
  type = object({
    resource_group = string, account = string, location = string, subnet_id = string, prefix = string,
    primary_zone   = string, replica_zone = string, primary_pool = string, replica_pool = string, quota_gib = number
  })
  default = null
  validation {
    condition = var.teamcenter_fsc == null ? true : (
      contains(["1", "2", "3"], var.teamcenter_fsc.primary_zone) &&
      contains(["1", "2", "3"], var.teamcenter_fsc.replica_zone) &&
      var.teamcenter_fsc.primary_zone != var.teamcenter_fsc.replica_zone &&
      can(regex("^[a-z][a-z0-9-]{1,35}$", var.teamcenter_fsc.prefix)) &&
      var.teamcenter_fsc.quota_gib >= 100 && var.teamcenter_fsc.quota_gib <= 102400 &&
      floor(var.teamcenter_fsc.quota_gib) == var.teamcenter_fsc.quota_gib
    )
    error_message = "Choose two distinct availability zones, a short lowercase volume prefix and an integer quota of 100–102400 GiB."
  }
}

data "azapi_client_config" "fsc" {
  count = var.teamcenter_fsc == null ? 0 : 1
}

# AzureRM 3.x lacks the volume's SMB 3 encryption switch.
locals {
  fsc_pool_root = var.teamcenter_fsc == null ? null : "${data.azapi_client_config.fsc[0].subscription_resource_id}/resourceGroups/${var.teamcenter_fsc.resource_group}/providers/Microsoft.NetApp/netAppAccounts/${var.teamcenter_fsc.account}/capacityPools"
  fsc_properties = var.teamcenter_fsc == null ? null : {
    subnetId        = var.teamcenter_fsc.subnet_id
    serviceLevel    = "Premium"
    usageThreshold  = var.teamcenter_fsc.quota_gib * 1073741824
    networkFeatures = "Standard"
    protocolTypes   = ["CIFS"]
    securityStyle   = "ntfs"
    smbEncryption   = true
  }
}

resource "azapi_resource" "fsc_primary" {
  count     = var.teamcenter_fsc == null ? 0 : 1
  type      = "Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01"
  name      = "${var.teamcenter_fsc.prefix}-primary"
  parent_id = "${local.fsc_pool_root}/${var.teamcenter_fsc.primary_pool}"
  location  = var.teamcenter_fsc.location
  tags      = local.tags
  body = {
    zones      = [var.teamcenter_fsc.primary_zone]
    properties = merge(local.fsc_properties, { creationToken = "${var.teamcenter_fsc.prefix}-primary" })
  }
}

resource "azapi_resource" "fsc_replica" {
  count     = var.teamcenter_fsc == null ? 0 : 1
  type      = "Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2025-01-01"
  name      = "${var.teamcenter_fsc.prefix}-replica"
  parent_id = "${local.fsc_pool_root}/${var.teamcenter_fsc.replica_pool}"
  location  = var.teamcenter_fsc.location
  tags      = local.tags
  body = {
    zones = [var.teamcenter_fsc.replica_zone]
    properties = merge(local.fsc_properties, {
      creationToken = "${var.teamcenter_fsc.prefix}-replica"
      volumeType    = "DataProtection"
      dataProtection = {
        replication = {
          endpointType           = "dst"
          remoteVolumeResourceId = azapi_resource.fsc_primary[0].id
          replicationSchedule    = "_10minutely"
        }
      }
    })
  }
}

output "teamcenter_fsc_volume_ids" {
  value = var.teamcenter_fsc == null ? {} : {
    primary = azapi_resource.fsc_primary[0].id
    replica = azapi_resource.fsc_replica[0].id
  }
}
