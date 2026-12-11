variable "ad_ds" {
  description = "Metadata of the joined storage account and the three synchronized Entra groups for this share. Supply after completing the AD DS join."
  type = object({
    domain_name         = string
    netbios_domain_name = string
    forest_name         = string
    domain_guid         = string
    domain_sid          = string
    storage_sid         = string
    groups = object({
      readers      = string
      contributors = string
      acl_admins   = string
    })
  })
  default = null

  validation {
    condition = var.ad_ds == null ? true : try(
      length(distinct([for id in values(var.ad_ds.groups) : lower(id)])) == 3 &&
      alltrue([for id in concat(values(var.ad_ds.groups), [var.ad_ds.domain_guid]) :
      can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", id))]) &&
      can(regex("^S-1-5-21-[0-9]+-[0-9]+-[0-9]+$", var.ad_ds.domain_sid)) &&
      startswith(var.ad_ds.storage_sid, "${var.ad_ds.domain_sid}-") &&
      can(regex("^S-1-5-21-[0-9]+-[0-9]+-[0-9]+-[0-9]+$", var.ad_ds.storage_sid)) &&
      alltrue([for value in [var.ad_ds.domain_name, var.ad_ds.netbios_domain_name, var.ad_ds.forest_name] : length(trimspace(value)) > 0]),
      false
    )
    error_message = "Supply the joined domain and storage object SIDs, domain GUID, names and three distinct Entra group object IDs."
  }
}

locals {
  smb_roles = {
    readers      = "Storage File Data SMB Share Reader"
    contributors = "Storage File Data SMB Share Contributor"
    acl_admins   = "Storage File Data SMB Admin"
  }
}

resource "azurerm_role_assignment" "smb_group" {
  for_each             = var.ad_ds == null ? {} : var.ad_ds.groups
  scope                = azurerm_storage_share.main.id
  role_definition_name = local.smb_roles[each.key]
  principal_id         = each.value
  principal_type       = "Group"
}
