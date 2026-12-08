# Azure OpenAI Service
resource "azurerm_cognitive_account" "openai" {
  name                = local.openai_name
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  kind                = "OpenAI"
  sku_name            = var.openai_sku_name

  custom_subdomain_name = local.openai_name

  identity {
    type = "SystemAssigned"
  }

  network_acls {
    default_action = var.enable_private_endpoints ? "Deny" : "Allow"
    ip_rules       = var.allowed_ip_addresses

    dynamic "virtual_network_rules" {
      for_each = var.enable_private_endpoints ? [azurerm_subnet.openai[0].id] : []
      content {
        subnet_id = virtual_network_rules.value
      }
    }
  }

  public_network_access_enabled = !var.enable_private_endpoints

  tags = local.common_tags
}

# gpt-4o Deployment for chat (rev B: upgraded from gpt-4 — deployment name kept generic)
resource "azurerm_cognitive_deployment" "gpt4" {
  name                 = "gpt-4o"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = var.gpt_model_name
    version = var.gpt_model_version
  }

  scale {
    type     = "Standard"
    capacity = var.gpt_deployment_capacity
  }
}

# text-embedding-3-large Deployment for RAG (rev B: upgraded from ada-002)
resource "azurerm_cognitive_deployment" "embedding" {
  name                 = "text-embedding-3-large"
  cognitive_account_id = azurerm_cognitive_account.openai.id

  model {
    format  = "OpenAI"
    name    = var.embedding_model_name
    version = var.embedding_model_version
  }

  scale {
    type     = "Standard"
    capacity = var.embedding_deployment_capacity
  }

  depends_on = [azurerm_cognitive_deployment.gpt4]
}

# Private Endpoint for Azure OpenAI (if enabled)
resource "azurerm_private_endpoint" "openai" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.openai_name}-pe"
  location            = local.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.private_endpoints[0].id

  private_service_connection {
    name                           = "${local.openai_name}-psc"
    private_connection_resource_id = azurerm_cognitive_account.openai.id
    is_manual_connection           = false
    subresource_names              = ["account"]
  }

  private_dns_zone_group {
    name                 = "openai-dns-zone-group"
    private_dns_zone_ids = [azurerm_private_dns_zone.openai[0].id]
  }

  tags = local.common_tags
}

# Private DNS Zone for Azure OpenAI (if enabled)
resource "azurerm_private_dns_zone" "openai" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "privatelink.openai.azure.com"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# Link Private DNS Zone to VNet
resource "azurerm_private_dns_zone_virtual_network_link" "openai" {
  count                 = var.enable_private_endpoints ? 1 : 0
  name                  = "${local.openai_name}-dns-link"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.openai[0].name
  virtual_network_id    = azurerm_virtual_network.main[0].id
  tags                  = local.common_tags
}