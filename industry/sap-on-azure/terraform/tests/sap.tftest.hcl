run "landscape_recovery_pair" {
  command = plan
  variables {
    sap_sid                 = "PRD"
    landscape_networking    = true
    site_code               = "dr"
    replication_peer_prefix = "10.64.65.0/24"
  }
  assert {
    condition = (
      azurerm_linux_virtual_machine.hana[0].computer_name == "hana-prd-0dr" &&
      azurerm_linux_virtual_machine.ascs[0].computer_name == "ascs-prd-0dr" &&
      azurerm_linux_virtual_machine.app["0"].computer_name == "app-prd-0dr" &&
      length([for r in azurerm_network_security_group.db.security_rule : r if r.name == "landscape-hana-dr" && r.source_address_prefix == "10.64.65.0/24" && r.destination_address_prefix == var.subnet_db_prefix && contains(r.destination_port_ranges, "40000-40099")]) == 1 &&
      length([for r in azurerm_network_security_group.db.security_rule : r if r.name == "landscape-hana-probe" && r.source_address_prefix == "AzureLoadBalancer" && contains(r.destination_port_ranges, "62503")]) == 1 &&
      length([for r in azurerm_network_security_group.app.security_rule : r if r.name == "landscape-ascs-probe" && contains(r.destination_port_ranges, "62100")]) == 1
    )
    error_message = "Production and recovery need distinct host names and scoped HANA synchronization, cluster and load-balancer probe paths."
  }
}
run "standalone_has_no_landscape_ingress" {
  command = plan
  assert {
    condition     = alltrue([for r in azurerm_network_security_group.db.security_rule : !startswith(r.name, "landscape-")])
    error_message = "The standalone starter must preserve its existing network policy."
  }
}

mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "random" {}

variables {
  project_name         = "saptest"
  sap_sid              = "HN1"
  admin_ssh_public_key = file("../../../scripts/fixtures/terraform-test.pub")
}

run "high_availability" {
  command = plan

  assert {
    condition = (
      length(azurerm_linux_virtual_machine.ascs) == 2 &&
      length(azurerm_linux_virtual_machine.hana) == 2 &&
      length(azurerm_linux_virtual_machine.app) == 2 &&
      one(azurerm_lb_rule.ascs).floating_ip_enabled && one(azurerm_lb_rule.hana).floating_ip_enabled &&
      one(azurerm_lb_probe.ascs).port == 62100 && one(azurerm_lb_probe.hana).port == 62503 &&
      azurerm_virtual_machine_data_disk_attachment.hana_data[*].lun == [0, 0] &&
      azurerm_virtual_machine_data_disk_attachment.hana_log[*].lun == [1, 1] &&
      azurerm_virtual_machine_data_disk_attachment.hana_shared[*].lun == [2, 2] &&
      azurerm_virtual_machine_data_disk_attachment.hana_backup[*].lun == [3, 3]
    )
    error_message = "Both ASCS and HANA pairs need floating IPs and their existing probe ports. HANA disks must keep their LUNs."
  }
  assert {
    condition = (
      azurerm_key_vault.main.rbac_authorization_enabled && azurerm_key_vault.main.purge_protection_enabled &&
      one(azurerm_log_analytics_workspace.main).retention_in_days == 30 &&
      length(azurerm_monitor_diagnostic_setting.ilb_ascs) == 1 &&
      length(azurerm_monitor_diagnostic_setting.ilb_hana) == 1 &&
      length(azurerm_netapp_account.main) == 0
    )
    error_message = "The default system must retain its protected vault and diagnostics."
  }
}

run "single_instance_with_netapp" {
  command = plan

  variables {
    enable_ha         = false
    enable_monitoring = false
    enable_anf        = true
    app_server_count  = 1
  }

  assert {
    condition = (
      length(azurerm_linux_virtual_machine.ascs) == 1 && length(azurerm_linux_virtual_machine.hana) == 1 &&
      length(azurerm_linux_virtual_machine.app) == 1 &&
      length(azurerm_lb_rule.ascs) == 0 && length(azurerm_lb_rule.hana) == 0 &&
      length(azurerm_log_analytics_workspace.main) == 0 &&
      one(azurerm_netapp_volume.sapmnt).volume_path == "sapmnt-hn1" &&
      one(azurerm_netapp_volume.hana_data).storage_quota_in_gb == var.hana_data_disk_size_gb &&
      one(azurerm_netapp_volume.hana_log).storage_quota_in_gb == var.hana_log_disk_size_gb &&
      one(azurerm_netapp_volume.hana_shared).storage_quota_in_gb == var.hana_shared_disk_size_gb
    )
    error_message = "The single-instance topology must retain its four NetApp volumes and omit HA load balancers and diagnostics."
  }
}
