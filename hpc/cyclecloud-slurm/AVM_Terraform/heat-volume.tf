variable "heat_volume" {
  description = "Optional NFSv4.1 working volume in an existing Azure NetApp Files capacity pool serving the Slurm nodes."
  type = object({
    pool_id           = string
    delegated_subnet  = string
    bootstrap_address = string
    worker_cidr       = string
    service_level     = string
    volume_name       = string
  })
  default = null
  validation {
    condition = var.heat_volume == null ? true : (
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.NetApp/netAppAccounts/[^/]+/capacityPools/[^/]+$", var.heat_volume.pool_id)) &&
      can(cidrhost("${var.heat_volume.bootstrap_address}/32", 0)) &&
      can(cidrnetmask(var.heat_volume.worker_cidr)) && !endswith(var.heat_volume.worker_cidr, "/0") &&
      contains(["Standard", "Premium", "Ultra"], var.heat_volume.service_level) &&
      can(regex("^[a-zA-Z][a-zA-Z0-9-]{0,62}$", var.heat_volume.volume_name))
    )
    error_message = "Select a capacity pool, one bootstrap IPv4 address, a bounded IPv4 worker CIDR and a supported service level."
  }
}

resource "azapi_resource" "heat_volume" {
  count     = var.heat_volume == null ? 0 : 1
  type      = "Microsoft.NetApp/netAppAccounts/capacityPools/volumes@2024-09-01"
  name      = var.heat_volume.volume_name
  parent_id = var.heat_volume.pool_id
  location  = var.location
  tags      = local.tags
  body = {
    properties = {
      creationToken   = var.heat_volume.volume_name
      serviceLevel    = var.heat_volume.service_level
      usageThreshold  = 107374182400
      subnetId        = var.heat_volume.delegated_subnet
      networkFeatures = "Standard"
      protocolTypes   = ["NFSv4.1"]
      securityStyle   = "unix"
      unixPermissions = "0775"
      exportPolicy = {
        rules = [
          { ruleIndex = 1, allowedClients = var.heat_volume.bootstrap_address, nfsv41 = true, unixReadWrite = true, hasRootAccess = true },
          { ruleIndex = 2, allowedClients = var.heat_volume.worker_cidr, nfsv41 = true, unixReadWrite = true, hasRootAccess = false }
        ]
      }
    }
  }
}

output "heat_volume_id" {
  value = one(azapi_resource.heat_volume[*].id)
}
