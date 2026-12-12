mock_provider "azurerm" {}
mock_provider "azapi" {}
variables { site = {
  sid          = "QAS",
  tier         = "quality",
  location     = "eastus2",
  vnet_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.Network/virtualNetworks/qas",
  hub_id       = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/connectivity/providers/Microsoft.Network/virtualNetworks/hub",
  app_cidr     = "10.64.32.0/24",
  workspace_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.OperationalInsights/workspaces/log-qas"
} }
run "isolated_nonproduction" {
  command = plan
  assert {
    condition = (
      azapi_resource.hub.body.properties.allowGatewayTransit &&
      azapi_resource.hub.parent_id == var.site.hub_id &&
      azapi_resource.hub.body.properties.remoteVirtualNetwork.id == var.site.vnet_id &&
      azurerm_virtual_network_peering.spoke.use_remote_gateways &&
      length(azurerm_virtual_network_peering.recovery) == 0 &&
      length(azurerm_netapp_volume.sapmnt.data_protection_replication) == 0 &&
      one(azurerm_netapp_volume.sapmnt.export_policy_rule[0].allowed_clients) == var.site.app_cidr &&
      azurerm_netapp_account.site.identity[0].type == "SystemAssigned" &&
      azurerm_monitor_diagnostic_setting.volume.log_analytics_workspace_id == var.site.workspace_id
    )
    error_message = "Each SID needs a private export, monitored NetApp account and regional gateway transit."
  }
}
run "production_has_direct_database_link" {
  command = plan
  variables { site = {
    sid          = "PRD",
    tier         = "production",
    location     = "eastus2",
    vnet_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.Network/virtualNetworks/primary",
    hub_id       = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/connectivity/providers/Microsoft.Network/virtualNetworks/hub",
    app_cidr     = "10.64.32.0/24",
    workspace_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.OperationalInsights/workspaces/log-primary",
    peer_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-recovery/providers/Microsoft.Network/virtualNetworks/recovery"
  } }
  assert {
    condition     = azurerm_virtual_network_peering.recovery[0].remote_virtual_network_id == var.site.peer_id && !azurerm_virtual_network_peering.recovery[0].allow_forwarded_traffic && !azurerm_virtual_network_peering.recovery[0].use_remote_gateways && length(azurerm_netapp_volume.sapmnt.data_protection_replication) == 0
    error_message = "Production needs a dedicated database partner with its own gateway and writable source export."
  }
}
run "recovery_replication" {
  command = plan
  variables { site = {
    sid          = "PRD",
    tier         = "recovery",
    location     = "westus2",
    vnet_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-recovery/providers/Microsoft.Network/virtualNetworks/recovery",
    hub_id       = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/connectivity/providers/Microsoft.Network/virtualNetworks/hub",
    app_cidr     = "10.64.32.0/24",
    workspace_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-recovery/providers/Microsoft.OperationalInsights/workspaces/log-recovery",
    peer_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.Network/virtualNetworks/primary",
    replication_source = {
      id       = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.NetApp/netAppAccounts/anf-prd-production/capacityPools/premium/volumes/sapmnt-prd",
      location = "eastus2"
    }
  } }
  assert {
    condition     = one(azurerm_netapp_volume.sapmnt.data_protection_replication).remote_volume_resource_id == var.site.replication_source.id && one(azurerm_netapp_volume.sapmnt.data_protection_replication).replication_frequency == "10minutes" && azurerm_virtual_network_peering.recovery[0].remote_virtual_network_id == var.site.peer_id
    error_message = "The recovery export needs the primary account's volume as the replication source."
  }
}
run "reject_nonproduction_partner" {
  command = plan
  variables { site = {
    sid          = "QAS",
    tier         = "quality",
    location     = "eastus2",
    vnet_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.Network/virtualNetworks/qas",
    hub_id       = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/connectivity/providers/Microsoft.Network/virtualNetworks/hub",
    app_cidr     = "10.64.32.0/24",
    workspace_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.OperationalInsights/workspaces/log-qas",
    peer_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.Network/virtualNetworks/primary"
  } }
  expect_failures = [var.site]
}
run "reject_shared_subscription" {
  command = plan
  variables { site = {
    sid          = "QAS",
    tier         = "quality",
    location     = "eastus2",
    vnet_id      = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.Network/virtualNetworks/qas",
    hub_id       = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-hub/providers/Microsoft.Network/virtualNetworks/hub",
    app_cidr     = "10.64.32.0/24",
    workspace_id = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-qas/providers/Microsoft.OperationalInsights/workspaces/log-qas"
  } }
  expect_failures = [var.site]
}
run "reject_unprotected_recovery" {
  command = plan
  variables { site = {
    sid                = "PRD",
    tier               = "recovery",
    location           = "westus2",
    vnet_id            = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-recovery/providers/Microsoft.Network/virtualNetworks/recovery",
    hub_id             = "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/connectivity/providers/Microsoft.Network/virtualNetworks/hub",
    app_cidr           = "10.64.32.0/24",
    workspace_id       = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-recovery/providers/Microsoft.OperationalInsights/workspaces/log-recovery",
    peer_id            = "/subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-primary/providers/Microsoft.Network/virtualNetworks/primary",
    replication_source = null
  } }
  expect_failures = [var.site]
}
