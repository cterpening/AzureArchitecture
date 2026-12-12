variable "multitier_recovery" {
  description = "Ordered recovery for already protected database, business and web VMs, with regional web endpoint FQDNs."
  type = object({
    dns_label      = string
    primary_host   = string
    secondary_host = string
    data_items     = list(string)
    business_items = list(string)
    web_items      = list(string)
  })
  default = null
  validation {
    condition = var.multitier_recovery == null ? true : (
      lower(var.location_primary) != lower(var.location_secondary) &&
      lower(var.multitier_recovery.primary_host) != lower(var.multitier_recovery.secondary_host) &&
      alltrue([for items in [var.multitier_recovery.data_items, var.multitier_recovery.business_items, var.multitier_recovery.web_items] : length(items) > 0]) &&
      length(distinct(concat(var.multitier_recovery.data_items, var.multitier_recovery.business_items, var.multitier_recovery.web_items))) ==
      length(concat(var.multitier_recovery.data_items, var.multitier_recovery.business_items, var.multitier_recovery.web_items)) &&
      alltrue([for item in concat(var.multitier_recovery.data_items, var.multitier_recovery.business_items, var.multitier_recovery.web_items) : can(regex("^[A-Za-z0-9_.-]+$", item))])
    )
    error_message = "Use two distinct regional hosts and distinct ASR item names in all three nonempty boot groups."
  }
}

resource "azurerm_site_recovery_replication_recovery_plan" "multitier" {
  count                     = var.multitier_recovery == null ? 0 : 1
  name                      = "regional-app-${var.environment}"
  recovery_vault_id         = azurerm_recovery_services_vault.asr.id
  source_recovery_fabric_id = azurerm_site_recovery_fabric.primary.id
  target_recovery_fabric_id = azurerm_site_recovery_fabric.secondary.id

  shutdown_recovery_group {}
  failover_recovery_group {}
  boot_recovery_group {
    replicated_protected_items = [for item in var.multitier_recovery.data_items : "${azurerm_site_recovery_protection_container.primary.id}/replicationProtectedItems/${item}"]
    post_action {
      name                      = "Verify-data-before-opening-app"
      type                      = "ManualActionDetails"
      fail_over_directions      = ["PrimaryToRecovery", "RecoveryToPrimary"]
      fail_over_types           = ["PlannedFailover", "UnplannedFailover", "TestFailover"]
      manual_action_instruction = "Fence the former writer (use an isolated network for test failover). Run the recovery watermark and writable-transaction check on the target database before resuming."
    }
  }
  boot_recovery_group {
    replicated_protected_items = [for item in var.multitier_recovery.business_items : "${azurerm_site_recovery_protection_container.primary.id}/replicationProtectedItems/${item}"]
  }
  boot_recovery_group {
    replicated_protected_items = [for item in var.multitier_recovery.web_items : "${azurerm_site_recovery_protection_container.primary.id}/replicationProtectedItems/${item}"]
  }
}

resource "azurerm_traffic_manager_profile" "multitier" {
  count                  = var.multitier_recovery == null ? 0 : 1
  name                   = "tm-${local.prefix}"
  resource_group_name    = azurerm_resource_group.secondary.name
  traffic_routing_method = "Priority"
  dns_config {
    relative_name = var.multitier_recovery.dns_label
    ttl           = 30
  }
  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/ready"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    tolerated_number_of_failures = 3
    expected_status_code_ranges  = ["200-200"]
  }
  tags = local.tags
}

resource "azurerm_traffic_manager_external_endpoint" "region" {
  for_each = var.multitier_recovery == null ? {} : {
    primary   = { host = var.multitier_recovery.primary_host, priority = 1 }
    secondary = { host = var.multitier_recovery.secondary_host, priority = 2 }
  }
  name       = each.key
  profile_id = azurerm_traffic_manager_profile.multitier[0].id
  target     = each.value.host
  priority   = each.value.priority
}
