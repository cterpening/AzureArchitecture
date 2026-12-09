variable "object_bucket" {
  description = "Optional read-only object access to an already populated directory of the NFS volume. Supply vault references and an existing Fabric gateway connection context."
  type = object({
    name                  = string
    path                  = string
    fqdn                  = string
    uid                   = number
    gid                   = number
    certificate_vault_uri = string
    certificate_name      = string
    credentials_vault_uri = string
    credentials_secret    = string
    fabric_workspace_id   = string
    fabric_gateway_id     = string
  })
  default = null
  validation {
    condition = var.object_bucket == null ? true : (
      can(regex("^[a-z][a-z0-9-]{1,61}[a-z0-9]$", var.object_bucket.name)) &&
      can(regex("^/[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)*$", var.object_bucket.path)) &&
      can(regex("^([a-zA-Z0-9-]+[.])+[a-zA-Z0-9-]+$", var.object_bucket.fqdn)) &&
      var.object_bucket.uid >= 1 && floor(var.object_bucket.uid) == var.object_bucket.uid &&
      var.object_bucket.gid >= 1 && floor(var.object_bucket.gid) == var.object_bucket.gid
    )
    error_message = "Provide a simple bucket name, populated subdirectory, DNS name and non-root integer UID/GID."
  }
}

data "azurerm_client_config" "object_bucket" {
  count = var.object_bucket == null ? 0 : 1
}

resource "azapi_resource" "object_bucket" {
  count                     = var.object_bucket == null ? 0 : 1
  type                      = "Microsoft.NetApp/netAppAccounts/capacityPools/volumes/buckets@2026-08-01"
  name                      = var.object_bucket.name
  parent_id                 = azurerm_netapp_volume.main.id
  schema_validation_enabled = false # The installed AzAPI v1 schema predates this bucket API.
  body = jsonencode({
    properties = {
      path           = var.object_bucket.path
      permissions    = "ReadOnly"
      fileSystemUser = { nfsUser = { userId = var.object_bucket.uid, groupId = var.object_bucket.gid } }
      server         = { fqdn = var.object_bucket.fqdn, onCertificateConflictAction = "Fail" }
      akvDetails = {
        certificateAkvDetails = { certificateKeyVaultUri = var.object_bucket.certificate_vault_uri, certificateName = var.object_bucket.certificate_name }
        credentialsAkvDetails = { credentialsKeyVaultUri = var.object_bucket.credentials_vault_uri, secretName = var.object_bucket.credentials_secret }
      }
    }
  })
}

output "object_shortcut_contract" {
  description = "Non-secret Fabric shortcut settings for the optional published bucket."
  value = var.object_bucket == null ? null : {
    kind        = "netappS3"
    tenantId    = data.azurerm_client_config.object_bucket[0].tenant_id
    workspaceId = var.object_bucket.fabric_workspace_id
    gatewayId   = var.object_bucket.fabric_gateway_id
    endpoint    = "https://${var.object_bucket.fqdn}"
    bucket      = azapi_resource.object_bucket[0].name
  }
}
