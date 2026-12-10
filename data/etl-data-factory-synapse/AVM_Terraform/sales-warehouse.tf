variable "sales_warehouse" {
  description = "Existing Azure SQL reporting database and Data Factory integration runtime for the optional incremental batch pipeline."
  type = object({
    server              = string
    database            = string
    integration_runtime = optional(string, "AutoResolveIntegrationRuntime")
  })
  default = null
  validation {
    condition = var.sales_warehouse == null ? true : alltrue([
      for value in [var.sales_warehouse.server, var.sales_warehouse.database, var.sales_warehouse.integration_runtime] : try(length(trimspace(value)) > 0, false)
    ])
    error_message = "Supply the SQL server hostname, database name and integration runtime."
  }
}

resource "azurerm_data_factory_linked_custom_service" "sales_warehouse" {
  count           = var.sales_warehouse == null ? 0 : 1
  name            = "SalesWarehouseSql"
  data_factory_id = module.factory_main.resource_id
  type            = "AzureSqlDatabase"
  type_properties_json = jsonencode({
    server                 = var.sales_warehouse.server
    database               = var.sales_warehouse.database
    authenticationType     = "SystemAssignedManagedIdentity"
    encrypt                = "mandatory"
    trustServerCertificate = false
  })
  integration_runtime {
    name = var.sales_warehouse.integration_runtime
  }
}

resource "azurerm_data_factory_pipeline" "sales_warehouse" {
  count           = var.sales_warehouse == null ? 0 : 1
  name            = "LoadSalesWarehouse"
  data_factory_id = module.factory_main.resource_id
  concurrency     = 1
  parameters      = { batchId = "" }
  activities_json = file("${path.module}/../warehouse/activities.json")
  depends_on      = [azurerm_data_factory_linked_custom_service.sales_warehouse]
}
