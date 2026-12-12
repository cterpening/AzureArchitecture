terraform {
  required_version = ">= 1.7"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 5.16" }
  }
}
provider "azurerm" {
  features {}
  resource_provider_registrations = "none"
}
variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "environment_id" { type = string }
variable "registry_host" { type = string }
variable "registry_identity_id" { type = string }
variable "licensed_image" { type = string }
resource "azurerm_container_app_job" "compiler" {
  name                         = var.name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  container_app_environment_id = var.environment_id
  replica_timeout_in_seconds   = 600
  replica_retry_limit          = 0
  manual_trigger_config {
    parallelism              = 1
    replica_completion_count = 1
  }
  identity {
    type         = "UserAssigned"
    identity_ids = [var.registry_identity_id]
  }
  registry {
    server   = var.registry_host
    identity = var.registry_identity_id
  }
  template {
    container {
      name   = "raincode"
      image  = var.licensed_image
      cpu    = 1
      memory = "2Gi"
    }
  }
  lifecycle {
    precondition {
      condition     = startswith(var.licensed_image, "${var.registry_host}/") && can(regex("@sha256:[0-9a-f]{64}$", var.licensed_image))
      error_message = "Choose a digest-pinned licensed image in the approved registry."
    }
  }
}
output "job_id" { value = azurerm_container_app_job.compiler.id }
