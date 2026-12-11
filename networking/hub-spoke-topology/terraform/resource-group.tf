# Resource Group for Hub-Spoke Topology
resource "azurerm_resource_group" "network" {
  name     = var.resource_group_name
  location = local.location
  tags     = var.tags
  lifecycle {
    precondition {
      condition     = var.spoke_connection == null || (length(local.participants) == 2 && (!local.inspect_traffic || var.enable_firewall))
      error_message = "Both named spokes must exist and firewall mode requires enable_firewall."
    }
  }
}
