variable "cluster_versions" {
  description = "Optional independently supported AKS patch versions. Blue is the primary cluster, green is secondary."
  type        = object({ blue = optional(string), green = optional(string) })
  default     = {}
  nullable    = false
  validation {
    condition     = alltrue([for v in values(var.cluster_versions) : v == null ? true : can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", v))])
    error_message = "Set each selected cluster to a supported major.minor.patch version."
  }
}

variable "release_dns" {
  description = "Optional private DNS release alias in an existing linked zone. The targets are distinct regional ingress FQDNs."
  type = object({
    zone               = string
    dns_resource_group = string
    record_name        = string
    blue_target        = string
    green_target       = string
    active_slot        = string
  })
  default = null
  validation {
    condition = var.release_dns == null ? true : (
      contains(["blue", "green"], var.release_dns.active_slot) && length(trimspace(var.release_dns.dns_resource_group)) > 0 &&
      can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.release_dns.record_name)) &&
      alltrue([for host in [var.release_dns.zone, var.release_dns.blue_target, var.release_dns.green_target, "${var.release_dns.record_name}.${var.release_dns.zone}"] :
        length(host) <= 253 && can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", host))
      ]) &&
      length(toset([var.release_dns.blue_target, var.release_dns.green_target, "${var.release_dns.record_name}.${var.release_dns.zone}"])) == 3
    )
    error_message = "Use blue or green, distinct lowercase DNS hostnames, an existing group and a single non-apex record name."
  }
}

data "azurerm_private_dns_zone" "release" {
  count               = var.release_dns == null ? 0 : 1
  name                = var.release_dns.zone
  resource_group_name = var.release_dns.dns_resource_group
}

resource "azurerm_private_dns_cname_record" "release" {
  count               = var.release_dns == null ? 0 : 1
  name                = var.release_dns.record_name
  private_dns_zone_id = data.azurerm_private_dns_zone.release[0].id
  ttl                 = 30
  record              = var.release_dns.active_slot == "blue" ? var.release_dns.blue_target : var.release_dns.green_target
  tags                = local.tags
}
