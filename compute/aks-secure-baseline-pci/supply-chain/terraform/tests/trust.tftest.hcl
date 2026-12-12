mock_provider "azurerm" {}
variables {
  registry_prefix      = "labfixture"
  resource_group_name  = "rg-proof"
  location             = "eastus"
  endpoint_subnet_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.Network/virtualNetworks/secure/subnets/registry"
  registry_dns_zone_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-dns/providers/Microsoft.Network/privateDnsZones/privatelink.azurecr.io"
  workspace_id         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.OperationalInsights/workspaces/security"
  kubelet_principal_id = "00000000-0000-0000-0000-000000000006"
  federation = {
    build   = { issuer = "https://issuer.example.test", subject = "sc://example/build" }
    promote = { issuer = "https://issuer.example.test", subject = "sc://example/promote" }
  }
}
override_resource {
  target          = azurerm_container_registry.stage["quarantine"]
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.ContainerRegistry/registries/labfixturequarantine" }
  override_during = plan
}
override_resource {
  target          = azurerm_container_registry.stage["approved"]
  values          = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.ContainerRegistry/registries/labfixtureapproved" }
  override_during = plan
}
override_resource {
  target          = azurerm_user_assigned_identity.pipeline["build"]
  values          = { principal_id = "00000000-0000-0000-0000-000000000004", id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-build" }
  override_during = plan
}
override_resource {
  target          = azurerm_user_assigned_identity.pipeline["promote"]
  values          = { principal_id = "00000000-0000-0000-0000-000000000005", id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-proof/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-promote" }
  override_during = plan
}
run "private_separate_trust" {
  command = plan
  assert {
    condition = length(azurerm_role_assignment.stage) == 4 && alltrue([
      for g in values(azurerm_role_assignment.stage) :
      contains([
        "labfixturequarantine/AcrPush/00000000-0000-0000-0000-000000000004",
        "labfixturequarantine/AcrPull/00000000-0000-0000-0000-000000000005",
        "labfixtureapproved/AcrPush/00000000-0000-0000-0000-000000000005",
        "labfixtureapproved/AcrPull/00000000-0000-0000-0000-000000000006"
      ], "${basename(g.scope)}/${g.role_definition_name}/${g.principal_id}")
    ]) && length(toset([for g in values(azurerm_role_assignment.stage) : "${g.scope}/${g.role_definition_name}/${g.principal_id}"])) == 4
    error_message = "The build writer, independent promoter and runtime reader must have separate registry scopes."
  }
  assert {
    condition = alltrue([for name, r in azurerm_container_registry.stage :
      !r.admin_enabled && !r.public_network_access_enabled && r.network_rule_bypass_option == "None" && r.role_assignment_mode == "LegacyRegistryPermissions" && azurerm_private_endpoint.stage[name].private_service_connection[0].private_connection_resource_id == r.id &&
      azurerm_private_endpoint.stage[name].private_dns_zone_group[0].private_dns_zone_ids == tolist([var.registry_dns_zone_id]) &&
      azurerm_monitor_diagnostic_setting.audit[name].target_resource_id == r.id &&
      azurerm_federated_identity_credential.pipeline["promote"].subject == "sc://example/promote"
    ])
    error_message = "Both registries require private connectivity, DNS and audit logs."
  }
}
run "reject_shared_federated_connection" {
  command = plan
  variables {
    federation = {
      build   = { issuer = "https://issuer.example.test", subject = "same" }
      promote = { issuer = "https://issuer.example.test", subject = "same" }
    }
  }
  expect_failures = [var.federation]
}
