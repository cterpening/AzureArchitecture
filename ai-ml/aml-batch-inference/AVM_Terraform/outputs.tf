output "resource_group_name" { value = azurerm_resource_group.main.name }

output "aml_workspace_id" { value = module.ml_main.resource_id }

output "batch_compute_cluster_name" { value = azurerm_machine_learning_compute_cluster.batch.name }

output "storage_account_name" { value = azurerm_storage_account.main.name }

output "container_registry_login_server" { value = azurerm_container_registry.main.login_server }
