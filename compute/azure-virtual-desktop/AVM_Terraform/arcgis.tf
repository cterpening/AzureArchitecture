variable "arcgis_pro" {
  type = object({
    gallery_image_version_id = string
    desktop_group_object_id  = string
    vm_size                  = optional(string, "Standard_NV12ads_A10_v5")
  })
  default     = null
  description = "Licensed ArcGIS Pro session-host image version, graphics VM size and the assigned desktop group."
  validation {
    condition     = var.arcgis_pro == null ? true : can(regex("(?i)^/subscriptions/[0-9a-f-]+/resourcegroups/[^/]+/providers/microsoft.compute/galleries/[^/]+/images/[^/]+/versions/[0-9]+[.][0-9]+[.][0-9]+$", var.arcgis_pro.gallery_image_version_id))
    error_message = "Supply an immutable Azure Compute Gallery image version with ArcGIS Pro, the display driver and the approved runtime."
  }
}
resource "azurerm_role_assignment" "arcgis_desktop" {
  count                = var.arcgis_pro == null ? 0 : 1
  scope                = azurerm_virtual_desktop_application_group.main.id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = var.arcgis_pro.desktop_group_object_id
  principal_type       = "Group"
}
