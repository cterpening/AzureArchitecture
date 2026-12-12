# ---------------------------------------------------------------------------
# AVD Host Pool
# ---------------------------------------------------------------------------

module "hostpool_main" {
  source  = "Azure/avm-res-desktopvirtualization-hostpool/azurerm"
  version = "0.6.0"

  resource_group_name                                = azurerm_resource_group.main.name
  location                                           = azurerm_resource_group.main.location
  tags                                               = local.common_tags
  virtual_desktop_host_pool_name                     = local.host_pool_name
  virtual_desktop_host_pool_type                     = var.host_pool_type
  virtual_desktop_host_pool_resource_group_name      = azurerm_resource_group.main.name
  virtual_desktop_host_pool_load_balancer_type       = var.load_balancer_type
  virtual_desktop_host_pool_maximum_sessions_allowed = var.max_sessions_allowed
  virtual_desktop_host_pool_tags                     = local.common_tags
  registration_expiration_period                     = "720h"
  tracing_tags_enabled                               = false
  enable_telemetry                                   = var.enable_avm_telemetry
}



# ---------------------------------------------------------------------------
# AVD Application Group (Desktop)
# ---------------------------------------------------------------------------

resource "azurerm_virtual_desktop_application_group" "main" {
  name                = local.app_group_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  type                = "Desktop"
  host_pool_id        = module.hostpool_main.resource_id
  friendly_name       = "Full Desktop"
  description         = "Full desktop application group"
  tags                = local.common_tags
}

# ---------------------------------------------------------------------------
# AVD Workspace
# ---------------------------------------------------------------------------

resource "azurerm_virtual_desktop_workspace" "main" {
  name                = local.workspace_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  friendly_name       = "${var.project_name} Virtual Desktop"
  description         = "Azure Virtual Desktop workspace"
  tags                = local.common_tags
}

resource "azurerm_virtual_desktop_workspace_application_group_association" "main" {
  workspace_id         = azurerm_virtual_desktop_workspace.main.id
  application_group_id = azurerm_virtual_desktop_application_group.main.id
}

# ---------------------------------------------------------------------------
# Session Host VMs
# ---------------------------------------------------------------------------

resource "azurerm_network_interface" "session_hosts" {
  count               = var.session_host_count
  name                = "nic-avd-${format("%02d", count.index + 1)}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.session_hosts.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_windows_virtual_machine" "session_hosts" {
  count               = var.session_host_count
  name                = "vm-avd-${format("%02d", count.index + 1)}-${local.resource_suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = var.arcgis_pro == null ? var.session_host_size : var.arcgis_pro.vm_size
  license_type        = var.arcgis_pro == null ? null : "Windows_Client"
  admin_username      = var.admin_username
  admin_password      = var.admin_password
  tags                = local.common_tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.main.id]
  }

  network_interface_ids = [azurerm_network_interface.session_hosts[count.index].id]

  os_disk {
    name                 = "osdisk-avd-${format("%02d", count.index + 1)}-${local.resource_suffix}"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  source_image_id = var.arcgis_pro == null ? null : var.arcgis_pro.gallery_image_version_id
  dynamic "source_image_reference" {
    for_each = var.arcgis_pro == null ? [true] : []
    content {
      publisher = "MicrosoftWindowsDesktop"
      offer     = "windows-11"
      sku       = "win11-25h2-avd"
      version   = "latest"
    }
  }
}

# ---------------------------------------------------------------------------
# Diagnostic Settings
# ---------------------------------------------------------------------------

resource "azurerm_monitor_diagnostic_setting" "host_pool" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-hostpool-${var.project_name}-${var.environment}"
  target_resource_id         = module.hostpool_main.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "Checkpoint"
  }

  enabled_log {
    category = "Error"
  }

  enabled_log {
    category = "Management"
  }

  enabled_log {
    category = "Connection"
  }
}

resource "azurerm_monitor_diagnostic_setting" "workspace" {
  count                      = var.enable_monitoring ? 1 : 0
  name                       = "diag-avdws-${var.project_name}-${var.environment}"
  target_resource_id         = azurerm_virtual_desktop_workspace.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main[0].id

  enabled_log {
    category = "Checkpoint"
  }

  enabled_log {
    category = "Error"
  }

  enabled_log {
    category = "Management"
  }
}
