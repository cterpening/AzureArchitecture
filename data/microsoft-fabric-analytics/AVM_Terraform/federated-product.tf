variable "fabric_capacity" {
  description = "Optional new F capacity. The default uses an existing paid Fabric capacity for the shortcut."
  type = object({
    name              = string
    sku               = string
    administrator_upn = string
  })
  default = null
  validation {
    condition = var.fabric_capacity == null ? true : (
      can(regex("^[a-z][a-z0-9]{2,62}$", var.fabric_capacity.name)) &&
      contains(["F2", "F4", "F8", "F16", "F32", "F64", "F128", "F256", "F512", "F1024", "F2048"], var.fabric_capacity.sku) &&
      can(regex("^[^ @]+@[^ @]+$", var.fabric_capacity.administrator_upn))
    )
    error_message = "Supply a valid 3–63 character capacity name, an F SKU and a capacity administrator UPN."
  }
}

module "capacity_main" {
  source  = "Azure/avm-res-fabric-capacity/azure"
  version = "0.3.0"

  count                  = var.fabric_capacity == null ? 0 : 1
  name                   = var.fabric_capacity.name
  parent_id              = azurerm_resource_group.main.id
  location               = azurerm_resource_group.main.location
  sku_name               = var.fabric_capacity.sku
  administration_members = [var.fabric_capacity.administrator_upn]
  tags                   = local.common_tags
  enable_telemetry       = var.enable_avm_telemetry
}

variable "federated_product" {
  description = "Optional producer-owned ADLS product for a single Fabric workspace identity in this tenant. The publisher subnet needs a Storage service endpoint."
  type = object({
    storage_account_name  = string
    workspace_id          = string
    identity_principal_id = string
    producer_group_id     = string
    publisher_subnet_id   = string
    warehouse_ingest      = optional(bool, false)
    recovery_archive = optional(object({
      writer_object_id = string
      reader_object_id = string
      retention_days   = number
    }))
  })
  default = null
  validation {
    condition = var.federated_product == null ? true : (
      can(regex("^[a-z0-9]{3,24}$", var.federated_product.storage_account_name)) &&
      alltrue([for id in [var.federated_product.workspace_id, var.federated_product.identity_principal_id, var.federated_product.producer_group_id] :
      can(regex("(?i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", id))]) &&
      length(distinct([lower(var.federated_product.workspace_id), lower(var.federated_product.identity_principal_id), lower(var.federated_product.producer_group_id)])) == 3 &&
      can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Network/virtualNetworks/[^/]+/subnets/[^/]+$", var.federated_product.publisher_subnet_id))
    )
    error_message = "Provide the product storage name, distinct workspace, identity and group GUIDs, and the publisher subnet resource ID."
  }
  validation {
    condition = try(var.federated_product.recovery_archive, null) == null ? true : (
      lower(var.federated_product.recovery_archive.writer_object_id) != lower(var.federated_product.recovery_archive.reader_object_id) &&
      alltrue([for id in [var.federated_product.recovery_archive.writer_object_id, var.federated_product.recovery_archive.reader_object_id] :
      can(regex("(?i)^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", id))]) &&
      floor(var.federated_product.recovery_archive.retention_days) == var.federated_product.recovery_archive.retention_days &&
      var.federated_product.recovery_archive.retention_days >= 1 && var.federated_product.recovery_archive.retention_days <= 146000
    )
    error_message = "Supply distinct checkpoint workload identity GUIDs and a valid whole-day retention period."
  }
}

locals {
  product = var.federated_product
}

# ARM manages the container even from a deployment host outside the storage firewall.
resource "azapi_resource" "product" {
  count     = local.product == null ? 0 : 1
  type      = "Microsoft.Storage/storageAccounts@2023-05-01"
  name      = local.product.storage_account_name
  parent_id = azurerm_resource_group.main.id
  location  = azurerm_resource_group.main.location
  tags      = local.common_tags
  body = {
    kind = "StorageV2"
    sku  = { name = "Standard_LRS" }
    properties = {
      isHnsEnabled             = true
      supportsHttpsTrafficOnly = true
      minimumTlsVersion        = "TLS1_2"
      allowBlobPublicAccess    = false
      allowSharedKeyAccess     = false
      publicNetworkAccess      = "Enabled"
      networkAcls = {
        defaultAction       = "Deny"
        bypass              = "None"
        virtualNetworkRules = [{ id = local.product.publisher_subnet_id, action = "Allow" }]
        resourceAccessRules = [{
          tenantId   = data.azurerm_client_config.current.tenant_id
          resourceId = "/subscriptions/00000000-0000-0000-0000-000000000000/resourcegroups/Fabric/providers/Microsoft.Fabric/workspaces/${local.product.workspace_id}"
        }]
      }
    }
  }
}

resource "azapi_resource" "published" {
  count     = local.product == null ? 0 : 1
  name      = "published"
  type      = "Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01"
  parent_id = "${azapi_resource.product[0].id}/blobServices/default"
  body      = { properties = { publicAccess = "None" } }
}

resource "azurerm_monitor_diagnostic_setting" "product" {
  count                          = local.product != null && var.enable_monitoring ? 1 : 0
  name                           = "published-blob-audit"
  target_resource_id             = "${azapi_resource.product[0].id}/blobServices/default"
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.main[0].id
  log_analytics_destination_type = "Dedicated"
  dynamic "enabled_log" {
    for_each = toset(["StorageRead", "StorageWrite", "StorageDelete"])
    content {
      category = enabled_log.value
    }
  }
}

resource "azurerm_role_assignment" "workspace_delegator" {
  count                = local.product == null ? 0 : 1
  scope                = azapi_resource.product[0].id
  role_definition_name = "Storage Blob Delegator"
  principal_id         = local.product.identity_principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "workspace_reader" {
  count                = local.product == null ? 0 : 1
  scope                = azapi_resource.published[0].id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = local.product.identity_principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "publisher" {
  count                = local.product == null ? 0 : 1
  scope                = azapi_resource.published[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = local.product.producer_group_id
  principal_type       = "Group"
}

output "shortcut_contract" {
  description = "Export with terraform output -json shortcut_contract for the Fabric shortcut client."
  value = local.product == null ? null : {
    tenantId            = data.azurerm_client_config.current.tenant_id
    workspaceId         = local.product.workspace_id
    identityPrincipalId = local.product.identity_principal_id
    storageAccountName  = local.product.storage_account_name
  }
}
