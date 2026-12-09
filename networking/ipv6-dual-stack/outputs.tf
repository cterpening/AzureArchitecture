output "resource_group_name" { value = azurerm_resource_group.main.name }
output "subnet_prefixes" { value = local.subnets }
output "probe_addresses" { value = local.probes }
output "probe_vm_names" { value = { for role, vm in azurerm_linux_virtual_machine.probe : role => vm.name } }
