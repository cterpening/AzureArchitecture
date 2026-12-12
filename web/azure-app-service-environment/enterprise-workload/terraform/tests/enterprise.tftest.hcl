mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    override_during = plan
    defaults        = { tenant_id = "00000000-0000-0000-0000-000000000099" }
  }
  mock_resource "azurerm_app_service_environment_v3" {
    override_during = plan
    defaults = {
      id                            = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-enterprisesample/providers/Microsoft.Web/hostingEnvironments/ase-enterprisesample"
      internal_inbound_ip_addresses = ["10.68.3.10"]
    }
  }
}
override_resource {
  target          = azurerm_user_assigned_identity.app["web"]
  override_during = plan
  values = {
    id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-enterprisesample/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-enterprisesample-web"
    client_id    = "00000000-0000-0000-0000-000000000021"
    principal_id = "00000000-0000-0000-0000-000000000022"
  }
}
override_resource {
  target          = azurerm_user_assigned_identity.app["api"]
  override_during = plan
  values = {
    id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-enterprisesample/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-enterprisesample-api"
    client_id    = "00000000-0000-0000-0000-000000000031"
    principal_id = "00000000-0000-0000-0000-000000000032"
  }
}
variables {
  name                    = "enterprisesample"
  listener_host           = "catalog.example.com"
  certificate_identity_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-enterprisesample/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cert-reader"
  certificate_secret_uri  = "https://fixture.vault.azure.net/secrets/tls"
  app_registrations       = { web = "00000000-0000-0000-0000-000000000011", api = "00000000-0000-0000-0000-000000000012" }
}
run "private_ase_and_gateway" {
  command = plan
  assert {
    condition = (
      azurerm_app_service_environment_v3.main.internal_load_balancing_mode == "Web, Publishing" &&
      azurerm_service_plan.main.app_service_environment_id == azurerm_app_service_environment_v3.main.id &&
      toset(keys(azurerm_private_dns_a_record.ase)) == toset(["*", "@", "*.scm"]) &&
      toset(azurerm_private_dns_a_record.ase["*"].records) == toset(["10.68.3.10"]) &&
      one(azurerm_application_gateway.regional.http_listener).host_name == var.listener_host &&
      one(azurerm_application_gateway.regional.backend_http_settings).protocol == "Https" &&
      one(azurerm_application_gateway.regional.probe).path == "/health" &&
      toset(one(one(azurerm_application_gateway.regional.url_path_map).path_rule).paths) == toset(["/catalog"]) &&
      one(azurerm_application_gateway.regional.url_path_map).default_backend_address_pool_name == "sink" &&
      one(azurerm_web_application_firewall_policy.regional.policy_settings).mode == "Prevention" &&
      one(azurerm_route_table.ase.route).next_hop_type == "VirtualAppliance" &&
      toset(one(azurerm_firewall_network_rule_collection.entra.rule).destination_addresses) == toset(["AzureActiveDirectory"])
    )
    error_message = "Keep TLS ingress with a single published path, private ASE DNS, and inspected application egress."
  }
}
run "caller_identities_and_private_data" {
  command = plan
  assert {
    condition = (
      one(azurerm_linux_web_app.app["web"].site_config).ip_restriction_default_action == "Deny" &&
      one(one(azurerm_linux_web_app.app["web"].site_config).ip_restriction).ip_address == "10.68.0.0/24" &&
      one(one(azurerm_linux_web_app.app["api"].site_config).ip_restriction).ip_address == "10.68.3.0/24" &&
      one(azurerm_linux_web_app.app["web"].auth_settings_v2).require_authentication &&
      one(azurerm_linux_web_app.app["api"].auth_settings_v2).unauthenticated_action == "Return401" &&
      toset(one(one(azurerm_linux_web_app.app["api"].auth_settings_v2).active_directory_v2).allowed_applications) == toset([azurerm_user_assigned_identity.app["web"].client_id]) &&
      azurerm_cosmosdb_sql_role_assignment.api_read.principal_id == azurerm_user_assigned_identity.app["api"].principal_id &&
      !azurerm_cosmosdb_account.data.public_network_access_enabled && !azurerm_cosmosdb_account.data.local_authentication_enabled &&
      toset(one(azurerm_private_endpoint.cosmos.private_service_connection).subresource_names) == toset(["Sql"]) &&
      length(azurerm_private_endpoint.cosmos.private_dns_zone_group) == 1 &&
      azurerm_private_dns_zone.cosmos.name == "privatelink.documents.azure.com"
    )
    error_message = "Only the web identity may call the private API, and only the API identity receives container read access."
  }
}
run "reject_shared_registration" {
  command = plan
  variables { app_registrations = { web = "00000000-0000-0000-0000-000000000011", api = "00000000-0000-0000-0000-000000000011" } }
  expect_failures = [var.app_registrations]
}
run "single_region_zone_redundancy" {
  command = plan
  variables { high_availability_enabled = true }
  assert {
    condition = (
      azurerm_app_service_environment_v3.main.zone_redundant && azurerm_service_plan.main.zone_balancing_enabled &&
      azurerm_service_plan.main.worker_count == 3 && one(azurerm_cosmosdb_account.data.geo_location).zone_redundant &&
      toset(azurerm_application_gateway.regional.zones) == toset(["1", "2", "3"]) &&
      toset(azurerm_firewall.egress.zones) == toset(["1", "2", "3"]) &&
      alltrue([for ip in azurerm_public_ip.main : toset(ip.zones) == toset(["1", "2", "3"])]) &&
      one(azurerm_managed_redis.catalog).high_availability_enabled && one(azurerm_managed_redis.catalog).public_network_access == "Disabled" &&
      !one(one(azurerm_managed_redis.catalog).default_database).access_keys_authentication_enabled &&
      one(one(azurerm_managed_redis.catalog).default_database).client_protocol == "Encrypted" &&
      one(azurerm_managed_redis_access_policy_assignment.web).object_id == azurerm_user_assigned_identity.app["web"].principal_id &&
      one(azurerm_private_dns_zone.redis).name == "privatelink.redis.azure.net" &&
      toset(one(one(azurerm_private_endpoint.redis).private_service_connection).subresource_names) == toset(["redisEnterprise"]) &&
      contains(keys(azurerm_linux_web_app.app["web"].app_settings), "REDIS_HOST") &&
      !contains(keys(azurerm_linux_web_app.app["api"].app_settings), "REDIS_HOST")
    )
    error_message = "The zonal workload requires three-zone infrastructure, three ASE workers, private HA Redis with web-only Entra access, and zone-redundant origin data."
  }
}
run "reject_versioned_listener_secret" {
  command = plan
  variables { certificate_secret_uri = "https://fixture.vault.azure.net/secrets/tls/version" }
  expect_failures = [var.certificate_secret_uri]
}
