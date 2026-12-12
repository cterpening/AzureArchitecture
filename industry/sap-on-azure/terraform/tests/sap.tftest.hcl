run "bw4hana_analytics_tier" {
  command = plan
  variables {
    sap_sid = "BWP"
    sap_application = {
      product        = "bw4hana", client_prefixes = ["172.16.48.0/24"],
      dispatcher_ips = ["10.1.0.42", "10.1.0.43"], web_vip = "10.1.0.44", ers_vip = "10.1.0.45",
      shared_export  = "10.1.3.4:/sapmnt-bwp"
    }
  }
  assert {
    condition = (
      output.sap_application_cluster.product == "bw4hana" && output.sap_application_cluster.sid == "BWP" &&
      output.sap_application_cluster.web_ip == "10.1.0.44" && output.sap_application_cluster.ers_ip == "10.1.0.45" &&
      output.sap_application_cluster.shared_export == "10.1.3.4:/sapmnt-bwp" &&
      alltrue([for k, nic in azurerm_network_interface.app : nic.ip_configuration[0].private_ip_address == var.sap_application.dispatcher_ips[tonumber(k)]]) &&
      length(azurerm_role_assignment.hana_fence_peer) == 2 && length(azurerm_role_assignment.central_services_fence) == 2 &&
      length(azurerm_network_interface_backend_address_pool_association.dispatcher) == 2 &&
      one(azurerm_lb_probe.dispatchers).request_path == "/sap/public/ping"
    )
    error_message = "The BW query tier requires its own SAP identity, shared export, private dispatchers and both fenced clusters."
  }
}

run "private_s4hana_application" {
  command = plan
  variables {
    sap_sid = "PRD"
    sap_application = {
      product = "s4hana",
      client_prefixes = [
        "172.16.32.0/24"
      ],
      dispatcher_ips = [
        "10.1.0.32",
        "10.1.0.33"
      ],
      web_vip       = "10.1.0.40",
      ers_vip       = "10.1.0.41",
      shared_export = "10.1.3.4:/sapmnt-prd"
    }
  }
  assert {
    condition = (
      length(azurerm_role_assignment.hana_fence_peer) == 2 && length(azurerm_role_assignment.central_services_fence) == 2 &&
      one([for frontend in azurerm_lb.ascs[0].frontend_ip_configuration : frontend.private_ip_address if frontend.name == "ers-frontend"]) == var.sap_application.ers_vip &&
      one(azurerm_lb_probe.ers).port == 62101 && one(azurerm_lb_rule.ers).frontend_ip_configuration_name == "ers-frontend" &&
      one(azurerm_lb_rule.dispatchers).frontend_ip_configuration_name == "web-frontend" &&
      one(azurerm_lb_rule.dispatchers).frontend_port == 443 && one(azurerm_lb_probe.dispatchers).request_path == "/sap/public/ping" &&
      length(azurerm_network_interface_backend_address_pool_association.dispatcher) == 2 &&
      alltrue([for k, nic in azurerm_network_interface.app : nic.ip_configuration[0].private_ip_address == var.sap_application.dispatcher_ips[tonumber(k)]]) &&
      length([for r in azurerm_network_security_group.app.security_rule : r if r.name == "private-web-dispatchers" && toset(r.destination_address_prefixes) == toset(var.sap_application.dispatcher_ips)]) == 1
    )
    error_message = "The S/4HANA tier needs separate ASCS/ERS probes and floating VIPs, peer fencing, a private HTTPS frontend and static Web Dispatcher targets."
  }
}

run "hana_fencing_with_probe" {
  command = plan
  variables { fence_hana = true }
  assert {
    condition = (
      length(azurerm_role_assignment.hana_fence_peer) == 2 && length(azurerm_role_assignment.hana_fence_discovery) == 2 &&
      toset(one(azurerm_role_definition.hana_fence[0].permissions).actions) == toset(["Microsoft.Compute/virtualMachines/read", "Microsoft.Compute/virtualMachines/instanceView/read", "Microsoft.Compute/virtualMachines/powerOff/action", "Microsoft.Compute/virtualMachines/start/action"]) &&
      alltrue([for action in one(azurerm_role_definition.hana_discovery[0].permissions).actions : endswith(action, "/read")]) &&
      local.hana_probe_port == 62500 && azurerm_linux_virtual_machine.hana[0].computer_name != azurerm_linux_virtual_machine.hana[1].computer_name &&
      length([for rule in azurerm_network_security_group.db.security_rule : rule if rule.name == "landscape-hana-probe" && rule.source_address_prefix == "AzureLoadBalancer" && contains(rule.destination_port_ranges, "62500")]) == 1
    )
    error_message = "The HANA pair needs separate OS names, peer power grants, read-only discovery and a port 62500 probe."
  }
}
run "reject_fencing_single_database" {
  command = plan
  variables {
    fence_hana = true
    enable_ha  = false
  }
  expect_failures = [azurerm_role_definition.hana_fence]
}

run "internet_edge_return_and_private_paths" {
  command = plan
  variables { internet_edge = {
    gateway_subnet = "10.1.2.0/24",
    dispatcher_ips = [
      "10.64.64.32",
      "10.64.64.33"
    ],
    router_ip    = "10.66.0.10",
    connector_ip = "10.66.0.11",
    sap_app_ips = [
      "10.64.64.16",
      "10.64.64.17"
    ],
    perimeter_cidr = "10.66.0.0/24",
    firewall_ip    = "10.1.1.4"
  } }
  assert {
    condition = (
      length(azurerm_subnet_route_table_association.internet_edge) == 1 &&
      one(azurerm_route_table.internet_edge[0].route).address_prefix == var.internet_edge.perimeter_cidr &&
      one(azurerm_route_table.internet_edge[0].route).next_hop_in_ip_address == var.internet_edge.firewall_ip &&
      length([for r in azurerm_network_security_group.app.security_rule : r if r.name == "web-dispatcher-tls" && r.source_address_prefix == var.internet_edge.gateway_subnet && toset(r.destination_address_prefixes) == toset(var.internet_edge.dispatcher_ips) && r.destination_port_range == "443"]) == 1 &&
      length([for r in azurerm_network_security_group.app.security_rule : r if r.name == "support-to-application" && r.source_address_prefix == var.internet_edge.router_ip && r.destination_port_range == "3200"]) == 1 &&
      length([for r in azurerm_network_security_group.app.security_rule : r if r.name == "connector-to-application" && r.source_address_prefix == var.internet_edge.connector_ip && r.destination_port_range == "44300"]) == 1
    )
    error_message = "Only the regional WAF, router and connector should reach their corresponding SAP endpoints, with a perimeter return route."
  }
}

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
