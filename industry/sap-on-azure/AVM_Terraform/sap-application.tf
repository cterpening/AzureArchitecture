variable "sap_application" {
  description = "Private S/4HANA or BW/4HANA application tier with ENSA2, Web Dispatchers and an existing NFSv4.1 SAP share."
  type = object({
    product = string, client_prefixes = list(string), dispatcher_ips = list(string),
    web_vip = string, ers_vip = string, shared_export = string
  })
  default = null
  validation {
    condition = var.sap_application == null || try(
      contains(["s4hana", "bw4hana"], var.sap_application.product) && length(var.sap_application.client_prefixes) > 0 &&
      alltrue([for c in var.sap_application.client_prefixes : can(cidrhost(c, 0)) && tonumber(split("/", c)[1]) > 0]) &&
      length(var.sap_application.dispatcher_ips) >= 2 &&
      length(distinct(concat(var.sap_application.dispatcher_ips, [var.sap_application.web_vip, var.sap_application.ers_vip]))) == length(var.sap_application.dispatcher_ips) + 2 &&
    can(regex("^[0-9.]+:/[A-Za-z0-9/_-]+$", var.sap_application.shared_export)), false)
    error_message = "Supply a supported product, private client prefixes, two distinct Web Dispatcher addresses, distinct VIPs and an NFS export."
  }
}
locals {
  application_ha  = var.sap_application != null
  hana_protected  = var.fence_hana || local.application_ha
  app_fence_nodes = local.application_ha && var.enable_ha ? { first = 0, second = 1 } : {}
  ers_instance    = (var.sap_ascs_instance_num + 1) % 98
  ers_probe       = 62100 + local.ers_instance
}
resource "azurerm_role_assignment" "central_services_fence" {
  for_each           = local.app_fence_nodes
  scope              = azurerm_linux_virtual_machine.ascs[1 - each.value].id
  principal_id       = azurerm_linux_virtual_machine.ascs[each.value].identity[0].principal_id
  role_definition_id = azurerm_role_definition.hana_fence[0].role_definition_resource_id
  principal_type     = "ServicePrincipal"
}
resource "azurerm_role_assignment" "central_services_discovery" {
  for_each           = local.app_fence_nodes
  scope              = local.fence_scope
  principal_id       = azurerm_linux_virtual_machine.ascs[each.value].identity[0].principal_id
  role_definition_id = azurerm_role_definition.hana_discovery[0].role_definition_resource_id
  principal_type     = "ServicePrincipal"
}
resource "azurerm_lb_probe" "ers" {
  count           = local.application_ha && var.enable_ha ? 1 : 0
  name            = "ers-health-probe"
  loadbalancer_id = module.lb_ascs[0].resource_id
  protocol        = "Tcp"
  port            = local.ers_probe
}
resource "azurerm_lb_rule" "ers" {
  count                          = local.application_ha && var.enable_ha ? 1 : 0
  name                           = "ers-ha-rule"
  loadbalancer_id                = module.lb_ascs[0].resource_id
  protocol                       = "All"
  frontend_port                  = 0
  backend_port                   = 0
  frontend_ip_configuration_name = "ers-frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.ascs[0].id]
  probe_id                       = azurerm_lb_probe.ers[0].id
  enable_floating_ip             = true
  idle_timeout_in_minutes        = 30
}
resource "azurerm_lb_backend_address_pool" "dispatchers" {
  count           = local.application_ha && var.enable_ha ? 1 : 0
  name            = "web-dispatchers"
  loadbalancer_id = module.lb_ascs[0].resource_id
}
resource "azurerm_network_interface_backend_address_pool_association" "dispatcher" {
  for_each                = local.application_ha && var.enable_ha ? azurerm_network_interface.app : {}
  network_interface_id    = each.value.id
  ip_configuration_name   = "ipconfig"
  backend_address_pool_id = azurerm_lb_backend_address_pool.dispatchers[0].id
}
resource "azurerm_lb_probe" "dispatchers" {
  count           = local.application_ha && var.enable_ha ? 1 : 0
  name            = "web-ping"
  loadbalancer_id = module.lb_ascs[0].resource_id
  protocol        = "Https"
  port            = 443
  request_path    = "/sap/public/ping"
}
resource "azurerm_lb_rule" "dispatchers" {
  count                          = local.application_ha && var.enable_ha ? 1 : 0
  name                           = "private-web"
  loadbalancer_id                = module.lb_ascs[0].resource_id
  protocol                       = "Tcp"
  frontend_port                  = 443
  backend_port                   = 443
  frontend_ip_configuration_name = "web-frontend"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.dispatchers[0].id]
  probe_id                       = azurerm_lb_probe.dispatchers[0].id
  idle_timeout_in_minutes        = 30
  lifecycle {
    precondition {
      condition     = try(length(var.sap_application.dispatcher_ips) == var.app_server_count && alltrue([for ip in concat(var.sap_application.dispatcher_ips, [var.sap_application.web_vip, var.sap_application.ers_vip]) : cidrhost("${ip}/${split("/", var.subnet_app_prefix)[1]}", 0) == cidrhost(var.subnet_app_prefix, 0) && !contains([for index in [0, 1, 2, 3, -1] : cidrhost(var.subnet_app_prefix, index)], ip)]), false)
      error_message = "Reserve one usable address per application VM and two additional VIPs in the application subnet."
    }
  }
}
output "sap_application_cluster" {
  value = local.application_ha && var.enable_ha ? {
    product        = var.sap_application.product, sid = var.sap_sid, subscription = split("/", local.fence_scope)[2],
    resource_group = azurerm_resource_group.main.name, shared_export = var.sap_application.shared_export,
    ascs_instance  = format("%02d", var.sap_ascs_instance_num), ers_instance = format("%02d", local.ers_instance),
    ascs_ip        = one([for frontend in data.azapi_resource.ascs_frontend[0].output.properties.frontendIPConfigurations : frontend.properties.privateIPAddress if frontend.name == "ascs-frontend"]), ers_ip = var.sap_application.ers_vip, web_ip = var.sap_application.web_vip,
    ascs_probe     = local.ascs_probe_port, ers_probe = local.ers_probe,
    nodes          = [for i, vm in azurerm_linux_virtual_machine.ascs : { hostname = vm.computer_name, vm_name = vm.name, address = azurerm_network_interface.ascs[i].private_ip_address }]
  } : null
}
