variable "mainframe_sync" {
  description = "Enable one-way Db2 customer journal replication. Supply nonsecret connection fields and a Key Vault password secret name."
  type = object({
    server                  = string
    database                = string
    username                = string
    certificate_common_name = string
    password_secret         = string
  })
  default = null
  validation {
    condition = var.mainframe_sync == null ? true : (
      can(regex("^[a-zA-Z0-9.-]+:[0-9]{1,5}$", var.mainframe_sync.server)) &&
      alltrue([for value in [var.mainframe_sync.database, var.mainframe_sync.username, var.mainframe_sync.certificate_common_name] : can(regex("^[a-zA-Z0-9._-]+$", value))]) &&
      can(regex("^[a-zA-Z0-9-]+$", var.mainframe_sync.password_secret))
    )
    error_message = "Use hostname:port and valid Db2, certificate, and Key Vault identifiers."
  }
}

resource "azurerm_data_factory_integration_runtime_self_hosted" "mainframe" {
  count           = var.mainframe_sync == null ? 0 : 1
  name            = "MainframeRuntime"
  data_factory_id = module.factory_main.resource_id
}

resource "azurerm_data_factory_linked_custom_service" "db2" {
  count           = var.mainframe_sync == null ? 0 : 1
  name            = "MainframeDb2"
  data_factory_id = module.factory_main.resource_id
  type            = "Db2"
  type_properties_json = jsonencode({
    connectionString = "server=${var.mainframe_sync.server};database=${var.mainframe_sync.database};authenticationType=Basic;username=${var.mainframe_sync.username};certificateCommonName=${var.mainframe_sync.certificate_common_name};"
    password = {
      type       = "AzureKeyVaultSecret"
      store      = { type = "LinkedServiceReference", referenceName = azurerm_data_factory_linked_service_key_vault.main.name }
      secretName = var.mainframe_sync.password_secret
    }
  })
  integration_runtime { name = azurerm_data_factory_integration_runtime_self_hosted.mainframe[0].name }
}

resource "azurerm_data_factory_linked_custom_service" "sync_sql" {
  count           = var.mainframe_sync == null ? 0 : 1
  name            = "MainframeSql"
  data_factory_id = module.factory_main.resource_id
  type            = "AzureSqlDatabase"
  type_properties_json = jsonencode({
    server                 = azurerm_mssql_server.main.fully_qualified_domain_name
    database               = azurerm_mssql_database.main.name
    authenticationType     = "SystemAssignedManagedIdentity"
    encrypt                = "mandatory"
    trustServerCertificate = false
  })
  integration_runtime { name = azurerm_data_factory_integration_runtime_self_hosted.mainframe[0].name }
}

resource "azurerm_data_factory_custom_dataset" "sync_journal" {
  count                = var.mainframe_sync == null ? 0 : 1
  data_factory_id      = module.factory_main.resource_id
  name                 = "MainframeJournal"
  type                 = "Db2Table"
  type_properties_json = jsonencode({ schema = "MF", table = "CUSTOMER_CHANGES" })
  linked_service { name = azurerm_data_factory_linked_custom_service.db2[0].name }
}

resource "azurerm_data_factory_custom_dataset" "sync_stage" {
  count                = var.mainframe_sync == null ? 0 : 1
  data_factory_id      = module.factory_main.resource_id
  name                 = "MainframeStage"
  type                 = "AzureSqlTable"
  type_properties_json = jsonencode({ schema = "dbo", table = "MfStage" })
  linked_service { name = azurerm_data_factory_linked_custom_service.sync_sql[0].name }
}

resource "azurerm_data_factory_pipeline" "mainframe_sync" {
  count           = var.mainframe_sync == null ? 0 : 1
  data_factory_id = module.factory_main.resource_id
  name            = "SyncMainframeCustomers"
  concurrency     = 1
  activities_json = file("${path.module}/../mainframe-sync/activities.json")
  depends_on      = [azurerm_data_factory_custom_dataset.sync_journal, azurerm_data_factory_custom_dataset.sync_stage]
}
