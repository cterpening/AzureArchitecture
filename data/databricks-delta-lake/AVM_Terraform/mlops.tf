variable "mlops_job" {
  description = "Register the three-stage shipment model lifecycle job on an existing Unity Catalog ML compute resource."
  type = object({
    identityId = string, cliVersion = string, name = string, clusterId = string, runAsApplicationId = string,
    configuration = object({
      source_table = string, source_version = number, max_rows = number, prediction_table = string,
      model_name   = string, experiment = string, strategy = string, alpha = number, max_mae = number, min_improvement = number
    })
  })
  default = null
}

resource "azurerm_resource_group_template_deployment" "mlops" {
  count               = var.mlops_job == null ? 0 : 1
  name                = "register-shipment-mlops"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../taxi-stream/registration.json")
  parameters_content = jsonencode({
    profile       = { value = "shipment-mlops" }
    location      = { value = azurerm_resource_group.main.location }
    workspaceHost = { value = module.databricks_main.databricks_workspace_url }
    publisher     = { value = file("${path.module}/../taxi-stream/register.py") }
    notebook      = { value = file("${path.module}/../mlops/model_workflow.py") }
    settings      = { value = var.mlops_job }
  })
}

output "mlops_job_id" {
  value = var.mlops_job == null ? null : jsondecode(azurerm_resource_group_template_deployment.mlops[0].output_content).jobId.value
}
