mock_provider "azurerm" {
  mock_data "azurerm_resource_group" {
    defaults = { location = "eastus" }
  }
}
variables {
  resource_group_name       = "rg-site"
  name_prefix               = "moodleproof"
  web_subnet_id             = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/virtualNetworks/learning/subnets/web"
  web_subnet_cidr           = "10.11.1.0/24"
  mysql_subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/virtualNetworks/learning/subnets/mysql"
  netapp_subnet_id          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/virtualNetworks/learning/subnets/anf"
  mysql_private_dns_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/privateDnsZones/learning.mysql.database.azure.com"
  gateway_backend_pool_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Network/applicationGateways/gateway/backendAddressPools/moodle"
  gallery_image_version_id  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.Compute/galleries/learning/images/moodle/versions/1.0.0"
  identity_id               = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.ManagedIdentity/userAssignedIdentities/moodleweb"
  identity_client_id        = "00000000-0000-0000-0000-000000000042"
  admin_ssh_public_key      = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQCrHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0dHR0d"
  wwwroot                   = "https://learn.example.org"
  app_image_id              = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  database_secret_uri       = "https://example.vault.azure.net/secrets/moodle-db"
  mysql_admin_password      = "Mock-Only-Example2026!"
}
run "paired_private_web_nodes" {
  command = plan
  override_resource {
    target          = azurerm_netapp_volume.data
    override_during = plan
    values          = { mount_target = [{ ip_address = "10.11.3.9", smb_server_fqdn = "" }] }
  }
  assert {
    condition     = output.mount_source == "10.11.3.9:/moodledata"
    error_message = "The Moodle nodes must mount the NFS volume by its single mount-target IP and existing export path."
  }
  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.mysql_metrics) == 0 &&
      tomap(local.tags) == tomap({
        Environment = "dev", Workload = "Moodle", ManagedBy = "Terraform",
        Owner       = "unassigned", CostCenter = "unassigned", DataClassification = "Unclassified"
      }) &&
      alltrue([for tags in [
        azurerm_netapp_account.site.tags, azurerm_netapp_pool.site.tags, azurerm_netapp_volume.data.tags,
        azurerm_mysql_flexible_server.site.tags, azurerm_linux_virtual_machine_scale_set.web.tags
      ] : tags == tomap(local.tags)])
    )
    error_message = "Tag every supported resource and keep paid external metrics export disabled by default."
  }
  assert {
    condition     = azurerm_linux_virtual_machine_scale_set.web.instances == 2 && length(azurerm_linux_virtual_machine_scale_set.web.network_interface[0].ip_configuration[0].public_ip_address) == 0 && contains(azurerm_linux_virtual_machine_scale_set.web.network_interface[0].ip_configuration[0].application_gateway_backend_address_pool_ids, var.gateway_backend_pool_id)
    error_message = "Two private web nodes must use the existing gateway backend pool."
  }
  assert {
    condition     = azurerm_mysql_flexible_server.site.version == "8.4" && azurerm_mysql_flexible_server.site.public_network_access == "Disabled" && azurerm_mysql_flexible_server.site.delegated_subnet_id == var.mysql_subnet_id && azurerm_mysql_flexible_database.site.collation == "utf8mb4_unicode_ci"
    error_message = "The two nodes require a private Moodle-compatible shared database."
  }
  assert {
    condition     = azurerm_netapp_pool.site.size_in_tb == 4 && azurerm_netapp_volume.data.storage_quota_in_gb == 100 && contains(azurerm_netapp_volume.data.protocols, "NFSv4.1") && length(azurerm_netapp_volume.data.export_policy_rule) == 1 && alltrue([for rule in azurerm_netapp_volume.data.export_policy_rule : !rule.root_access_enabled && rule.unix_read_write && contains(rule.allowed_clients, var.web_subnet_cidr)])
    error_message = "Normal NFS writes are scoped to the web subnet with root squashed."
  }
}
run "one_maintenance_host" {
  command = plan
  variables { bootstrap_host_cidr = "10.11.1.14/32" }
  assert {
    condition     = length(azurerm_netapp_volume.data.export_policy_rule) == 2 && length([for rule in azurerm_netapp_volume.data.export_policy_rule : rule if rule.root_access_enabled && rule.rule_index == 1 && contains(rule.allowed_clients, "10.11.1.14/32")]) == 1
    error_message = "Temporary root access must be limited to one bootstrap host."
  }
}
run "reject_broad_bootstrap" {
  command = plan
  variables { bootstrap_host_cidr = "10.11.1.0/24" }
  expect_failures = [var.bootstrap_host_cidr]
}
run "reject_unrestricted_app_export" {
  command = plan
  variables { web_subnet_cidr = "0.0.0.0/0" }
  expect_failures = [var.web_subnet_cidr]
}

run "mysql_metrics_and_tag_ownership" {
  command = plan
  variables {
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.OperationalInsights/workspaces/learning"
    tags                       = { Environment = "stage", Owner = "learning-team", CostCenter = "training", DataClassification = "Internal", RegionGroup = "primary" }
  }
  override_resource {
    target          = azurerm_mysql_flexible_server.site
    override_during = plan
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.DBforMySQL/flexibleServers/mysql-moodleproof"
    }
  }
  assert {
    condition = (
      azurerm_monitor_diagnostic_setting.mysql_metrics[0].target_resource_id == azurerm_mysql_flexible_server.site.id &&
      azurerm_monitor_diagnostic_setting.mysql_metrics[0].log_analytics_workspace_id == var.log_analytics_workspace_id &&
      length(azurerm_monitor_diagnostic_setting.mysql_metrics[0].enabled_log) == 0 &&
      one(azurerm_monitor_diagnostic_setting.mysql_metrics[0].enabled_metric).category == "AllMetrics"
    )
    error_message = "Only MySQL platform metrics should go to the selected workspace."
  }
  assert {
    condition = alltrue([for tags in [
      azurerm_netapp_account.site.tags, azurerm_netapp_pool.site.tags, azurerm_netapp_volume.data.tags,
      azurerm_mysql_flexible_server.site.tags, azurerm_linux_virtual_machine_scale_set.web.tags
      ] : tags == tomap(merge(var.tags, { Workload = "Moodle", ManagedBy = "Terraform" }))
    ])
    error_message = "Each supported resource must receive owner overrides, additional tags and remaining defaults."
  }
}
