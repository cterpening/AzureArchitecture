mock_provider "azurerm" {
  mock_data "azurerm_private_dns_zone" {
    defaults = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dns/providers/Microsoft.Network/privateDnsZones/apps.example.test" }
  }
}
mock_provider "azapi" {}

variables {
  cluster_versions = { blue = "1.35.8", green = "1.36.4" }
  ingress_targets  = { primary = "primary.example.org", secondary = "secondary.example.org" }
  release_dns = {
    zone               = "apps.example.test"
    dns_resource_group = "rg-dns"
    record_name        = "api"
    blue_target        = "blue.apps.example.test"
    green_target       = "green.apps.example.test"
    active_slot        = "green"
  }
}

run "promote_green_independently" {
  command = plan
  assert {
    condition = (
      azurerm_kubernetes_cluster.primary.kubernetes_version == "1.35.8" &&
      azurerm_kubernetes_cluster.primary.default_node_pool[0].orchestrator_version == "1.35.8" &&
      azurerm_kubernetes_cluster.secondary.kubernetes_version == "1.36.4" &&
      azurerm_kubernetes_cluster.secondary.default_node_pool[0].orchestrator_version == "1.36.4" &&
      data.azurerm_private_dns_zone.release[0].resource_group_name == "rg-dns" &&
      data.azurerm_private_dns_zone.release[0].name == "apps.example.test" &&
      azurerm_private_dns_cname_record.release[0].private_dns_zone_id == data.azurerm_private_dns_zone.release[0].id &&
      azurerm_private_dns_cname_record.release[0].name == "api" &&
      azurerm_private_dns_cname_record.release[0].ttl == 30 &&
      azurerm_private_dns_cname_record.release[0].record == "green.apps.example.test" &&
      azurerm_traffic_manager_external_endpoint.ingress["primary"].priority == 1 &&
      azurerm_traffic_manager_external_endpoint.ingress["secondary"].priority == 2
    )
    error_message = "Green promotion must retain independently versioned clusters and both DR priorities."
  }
}

run "roll_back_to_retained_blue" {
  command = plan
  variables {
    release_dns = {
      zone        = "apps.example.test", dns_resource_group = "rg-dns", record_name = "api"
      blue_target = "blue.apps.example.test", green_target = "green.apps.example.test", active_slot = "blue"
    }
  }
  assert {
    condition = (
      length(azurerm_private_dns_cname_record.release) == 1 &&
      azurerm_private_dns_cname_record.release[0].record == "blue.apps.example.test" &&
      azurerm_kubernetes_cluster.primary.kubernetes_version == "1.35.8" &&
      azurerm_kubernetes_cluster.secondary.kubernetes_version == "1.36.4" &&
      azurerm_traffic_manager_external_endpoint.ingress["primary"].target == "primary.example.org" &&
      azurerm_traffic_manager_external_endpoint.ingress["secondary"].target == "secondary.example.org"
    )
    error_message = "Rollback points the same alias at blue while retaining green and public ingress."
  }
}

run "reject_release_dns_cycle" {
  command = plan
  variables {
    release_dns = {
      zone        = "apps.example.test", dns_resource_group = "rg-dns", record_name = "api"
      blue_target = "blue.apps.example.test", green_target = "api.apps.example.test", active_slot = "green"
    }
  }
  expect_failures = [var.release_dns]
}

run "reject_version_alias" {
  command = plan
  variables { cluster_versions = { green = "latest" } }
  expect_failures = [var.cluster_versions]
}
