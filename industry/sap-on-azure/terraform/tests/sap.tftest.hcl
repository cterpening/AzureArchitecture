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
