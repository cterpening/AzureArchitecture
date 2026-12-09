variable "taxi_job" {
  description = "Register the versioned taxi job on an existing UC compute resource. See the taxi stream guide."
  type = object({
    identityId             = string
    cliVersion             = string
    name                   = string
    clusterId              = string
    runAsApplicationId     = string
    brokerReceiverObjectId = optional(string)
    configuration = object({
      mode        = string
      bronze      = string
      silver      = string
      gold        = string
      checkpoints = string
      zones       = string
      landing     = optional(string)
      namespace   = optional(string)
      rides_hub   = optional(string)
      fares_hub   = optional(string)
      credential  = optional(string)
      cosmos = optional(object({
        endpoint   = string
        database   = string
        container  = string
        credential = string
      }))
    })
  })
  default = null
}

resource "azurerm_resource_group_template_deployment" "taxi_job" {
  count               = var.taxi_job == null ? 0 : 1
  name                = "register-taxi-stream"
  resource_group_name = azurerm_resource_group.main.name
  deployment_mode     = "Incremental"
  template_content    = file("${path.module}/../../databricks-delta-lake/taxi-stream/registration.json")
  parameters_content = jsonencode({
    location      = { value = azurerm_resource_group.main.location }
    workspaceHost = { value = module.databricks_main.databricks_workspace_url }
    publisher     = { value = file("${path.module}/../../databricks-delta-lake/taxi-stream/register.py") }
    notebook      = { value = file("${path.module}/../../databricks-delta-lake/taxi-stream/pipeline.py") }
    settings      = { value = var.taxi_job }
  })
}

output "taxi_job_id" {
  value = var.taxi_job == null ? null : jsondecode(azurerm_resource_group_template_deployment.taxi_job[0].output_content).jobId.value
}
