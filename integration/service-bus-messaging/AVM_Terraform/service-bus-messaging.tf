# ---------------------------------------------------------------------------
# Core workload resources
# ---------------------------------------------------------------------------

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = local.location
  tags     = local.common_tags
}

resource "azurerm_key_vault" "main" {
  name                       = local.key_vault_name
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  tags                       = local.common_tags

  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }
}

module "namespace_main" {
  source  = "Azure/avm-res-servicebus-namespace/azurerm"
  version = "0.5.0"

  name                = local.sb_namespace_name
  location            = azurerm_resource_group.main.location
  tags                = local.common_tags
  resource_group_name = azurerm_resource_group.main.name
  network_rule_config = { default_action = "Allow", trusted_services_allowed = false }
  sku                 = var.service_bus_sku
  enable_telemetry    = false
}

resource "azurerm_servicebus_queue" "queues" {
  for_each     = var.queues
  name         = each.key
  namespace_id = module.namespace_main.resource_id

  max_size_in_megabytes                = each.value.max_size_in_megabytes
  default_message_ttl                  = each.value.default_message_ttl
  dead_lettering_on_message_expiration = each.value.enable_dead_lettering
}

resource "azurerm_servicebus_topic" "topics" {
  for_each     = var.topics
  name         = each.key
  namespace_id = module.namespace_main.resource_id

  max_size_in_megabytes = each.value.max_size_in_megabytes
}

resource "azurerm_servicebus_subscription" "subs" {
  for_each = {
    for pair in flatten([
      for topic_key, topic in var.topics : [
        for sub in topic.subscriptions : {
          key       = "${topic_key}/${sub}"
          topic_key = topic_key
          sub_name  = sub
        }
      ]
    ]) : pair.key => pair
  }
  name               = each.value.sub_name
  topic_id           = azurerm_servicebus_topic.topics[each.value.topic_key].id
  max_delivery_count = 10
}

resource "azurerm_role_assignment" "identity_sb_sender" {
  scope                = module.namespace_main.resource_id
  role_definition_name = "Azure Service Bus Data Sender"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}

resource "azurerm_role_assignment" "identity_sb_receiver" {
  scope                = module.namespace_main.resource_id
  role_definition_name = "Azure Service Bus Data Receiver"
  principal_id         = azurerm_user_assigned_identity.main.principal_id
}
