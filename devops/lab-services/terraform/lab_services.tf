# Azure Lab Services — Lab Plan + Lab
# azurerm_lab_service_plan and azurerm_lab_service_lab are available in azurerm 3.x

resource "azurerm_lab_service_plan" "this" {
  name                = local.lab_plan_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location

  allowed_regions = [local.location]

  default_auto_shutdown {
    disconnect_delay = "PT30M"
    idle_delay       = "PT15M"
    no_connect_delay = "PT15M"
    shutdown_on_idle = "UserAbsence"
  }

  default_connection {
    client_rdp_access = "Public"
    client_ssh_access = "Public"
    web_rdp_access    = "Private"
    web_ssh_access    = "Private"
  }

  tags = local.tags
}

resource "azurerm_lab_service_lab" "this" {
  name                = "lab-${var.workload}-${var.environment}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  lab_plan_id         = azurerm_lab_service_plan.this.id
  title               = "Lab for ${var.workload}"
  description         = "Azure Lab Services lab for ${var.workload} (${var.environment})"

  security {
    open_access_enabled = false
  }

  connection_setting {
    client_rdp_access = "Public"
    client_ssh_access = "Public"
  }

  virtual_machine {
    admin_user {
      username = "labadmin"
      password = var.admin_password
    }
    image_reference {
      offer     = "WindowsServer"
      publisher = "MicrosoftWindowsServer"
      sku       = "2019-Datacenter"
      version   = "latest"
    }
    sku {
      name     = "Classic_Fsv2_2_4GB_128_S_SSD"
      capacity = 5
    }
  }

  tags = local.tags
}
