variable "fence_hana" {
  description = "Configure the instance 00 HANA pair's managed identities for Azure power fencing and export the private cluster inventory."
  type        = bool
  default     = false
}
locals {
  hana_fence_nodes = local.hana_protected && var.enable_ha ? { primary = 0, secondary = 1 } : {}
  fence_scope      = azurerm_resource_group.main.id
}
resource "azurerm_role_definition" "hana_fence" {
  count              = local.hana_protected ? 1 : 0
  name               = "SAP HANA peer fencing ${substr(sha256(local.fence_scope), 0, 12)}"
  scope              = local.fence_scope
  role_definition_id = uuidv5("url", "${lower(local.fence_scope)}/hana-peer-fencing")
  description        = "Allow the SAP cluster to inspect and power-cycle its assigned peer VM."
  assignable_scopes  = [local.fence_scope]
  permissions {
    actions = [
      "Microsoft.Compute/virtualMachines/read",
      "Microsoft.Compute/virtualMachines/instanceView/read",
      "Microsoft.Compute/virtualMachines/powerOff/action",
      "Microsoft.Compute/virtualMachines/start/action",
    ]
  }
  lifecycle {
    precondition {
      condition     = var.enable_ha
      error_message = "HANA power fencing requires both nodes. Enable high availability."
    }
  }
}
resource "azurerm_role_assignment" "hana_fence_peer" {
  for_each           = local.hana_fence_nodes
  scope              = azurerm_linux_virtual_machine.hana[1 - each.value].id
  principal_id       = azurerm_linux_virtual_machine.hana[each.value].identity[0].principal_id
  role_definition_id = azurerm_role_definition.hana_fence[0].role_definition_resource_id
  principal_type     = "ServicePrincipal"
}
resource "azurerm_role_definition" "hana_discovery" {
  count              = local.hana_protected ? 1 : 0
  name               = "SAP HANA fence discovery ${substr(sha256(local.fence_scope), 0, 12)}"
  scope              = local.fence_scope
  role_definition_id = uuidv5("url", "${lower(local.fence_scope)}/hana-fence-discovery")
  assignable_scopes  = [local.fence_scope]
  permissions {
    actions = ["Microsoft.Compute/virtualMachines/read", "Microsoft.Compute/virtualMachines/instanceView/read"]
  }
}
resource "azurerm_role_assignment" "hana_fence_discovery" {
  for_each           = local.hana_fence_nodes
  scope              = local.fence_scope
  principal_id       = azurerm_linux_virtual_machine.hana[each.value].identity[0].principal_id
  role_definition_id = azurerm_role_definition.hana_discovery[0].role_definition_resource_id
  principal_type     = "ServicePrincipal"
}

output "hana_cluster" {
  description = "Read-only input to hana-scale-up/render_cluster.py."
  value = local.hana_protected && var.enable_ha ? {
    sid            = var.sap_sid, instance = "00", subscription = split("/", local.fence_scope)[2],
    resource_group = azurerm_resource_group.main.name, probe_port = local.hana_probe_port,
    virtual_ip     = data.azapi_resource.hana_frontend[0].output.properties.frontendIPConfigurations[0].properties.privateIPAddress,
    nodes = [for i, vm in azurerm_linux_virtual_machine.hana : {
      hostname = vm.computer_name, vm_name = vm.name, address = azurerm_network_interface.hana[i].private_ip_address
    }]
  } : null
}
