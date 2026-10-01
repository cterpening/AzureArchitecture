# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.workload}-${local.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = ["10.0.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "hsm" {
  name                 = "snet-payment-hsm"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.0.0.0/24"]

  delegation {
    name = "payment-hsm-delegation"
    service_delegation {
      name = "Microsoft.HardwareSecurityModules/dedicatedHSMs"
      actions = [
        "Microsoft.Network/networkinterfaces/*",
        "Microsoft.Network/virtualNetworks/subnets/join/action",
      ]
    }
  }
}

resource "azurerm_resource_group_template_deployment" "payment_hsm" {
  name                = "payment-hsm"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    parameters     = {}
    resources = [
      {
        type       = "Microsoft.HardwareSecurityModules/dedicatedHSMs"
        apiVersion = "2021-11-30"
        name       = "phsm-${var.workload}-${local.environment}"
        location   = local.location
        sku = {
          name = "payShield10K_LMK1_CPS60"
        }
        properties = {
          networkProfile = {
            subnet = {
              id = azurerm_subnet.hsm.id
            }
          }
          stampId = "stamp1"
        }
      }
    ]
    outputs = {}
  })

  depends_on = [azurerm_subnet.hsm]
}