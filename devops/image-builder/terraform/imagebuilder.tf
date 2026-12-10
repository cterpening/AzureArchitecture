data "azurerm_subscription" "current" {}

resource "azurerm_user_assigned_identity" "builder" {
  name                = local.identity_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = local.tags
}

# Grant Image Builder identity Contributor on the resource group
resource "azurerm_role_assignment" "builder_contrib" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.builder.principal_id
}

resource "azurerm_shared_image_gallery" "main" {
  name                = local.gallery_name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  description         = "Shared image gallery for ${var.workload}"
  tags                = local.tags
}

resource "azurerm_shared_image" "ubuntu" {
  name                = "ubuntu-22-04-lts"
  gallery_name        = azurerm_shared_image_gallery.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  hyper_v_generation  = "V1"
  tags                = local.tags

  identifier {
    publisher = "myorg"
    offer     = "ubuntu-server"
    sku       = "22-04-lts-hardened"
  }
}

resource "azurerm_shared_image" "ubuntu_gen2" {
  count = var.image_generation == "V2" ? 1 : 0

  name                = "ubuntu-22-04-lts-gen2"
  gallery_name        = azurerm_shared_image_gallery.main.name
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  hyper_v_generation  = "V2"
  tags                = local.tags

  identifier {
    publisher = "myorg"
    offer     = "ubuntu-server"
    sku       = "22-04-lts-hardened-gen2"
  }
}

locals {
  ubuntu_sku            = var.image_generation == "V2" ? "server" : "server-gen1"
  distribution_image_id = var.image_generation == "V2" ? azurerm_shared_image.ubuntu_gen2[0].id : azurerm_shared_image.ubuntu.id
}

# Azure Image Builder template — deployed via ARM template as
# azurerm_image_builder_template is not available in AzureRM 3.x
resource "azurerm_resource_group_template_deployment" "image_template" {
  name                = local.template_name
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  tags                = local.tags

  template_content = jsonencode({
    "$schema"      = "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#"
    contentVersion = "1.0.0.0"
    resources = [
      {
        type       = "Microsoft.VirtualMachineImages/imageTemplates"
        apiVersion = "2023-07-01"
        name       = local.template_name
        location   = local.location
        tags       = local.tags
        identity = {
          type = "UserAssigned"
          userAssignedIdentities = {
            (azurerm_user_assigned_identity.builder.id) = {}
          }
        }
        properties = {
          source = {
            type      = "PlatformImage"
            publisher = "Canonical"
            offer     = "ubuntu-22_04-lts"
            sku       = local.ubuntu_sku
            version   = "latest"
          }
          customize = [
            {
              type   = "Shell"
              name   = "harden"
              inline = ["sudo apt-get update -y", "sudo apt-get upgrade -y"]
            }
          ]
          distribute = [
            {
              type               = "SharedImage"
              galleryImageId     = local.distribution_image_id
              runOutputName      = "ubuntu-output"
              replicationRegions = [local.location]
            }
          ]
        }
      }
    ]
  })

  depends_on = [
    azurerm_role_assignment.builder_contrib,
    azurerm_shared_image.ubuntu
  ]
}
