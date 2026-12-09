variable "prefix" {
  type        = string
  description = "Globally unique lowercase name prefix. Add a deployment-specific suffix."
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{5,16}$", var.prefix))
    error_message = "Use 6 to 17 lowercase letters or digits, starting with a letter."
  }
}

variable "location" {
  type    = string
  default = "eastus2"
}

variable "model" {
  type = object({ name = string, version = string, sku = string, capacity = number })
  default = {
    name     = "gpt-5.1"
    version  = "2025-11-13"
    sku      = "Standard"
    capacity = 10
  }
  validation {
    condition     = contains(["Standard", "GlobalStandard"], var.model.sku) && var.model.capacity > 0 && floor(var.model.capacity) == var.model.capacity
    error_message = "Select a regional Standard or GlobalStandard offer and a positive integer capacity."
  }
}

variable "ui" {
  description = "Set after building the images and registering the agent. The reference uses a versionless Key Vault URI for the Entra web application secret."
  type        = object({ client_id = string, secret_uri = string, image_tag = string })
  default     = null
  validation {
    condition = var.ui == null ? true : (
      can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.ui.client_id)) &&
      can(regex("^https://[a-zA-Z0-9-]+[.]vault[.]azure[.]net/secrets/[a-zA-Z0-9-]+$", var.ui.secret_uri)) &&
      can(regex("^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$", var.ui.image_tag)) && var.ui.image_tag != "latest"
    )
    error_message = "Supply the Entra client UUID, versionless public-cloud Key Vault secret URI and a release tag other than latest."
  }
}

variable "agent_principal_id" {
  description = "Hosted agent instance identity object ID returned by Foundry after registering the version. Empty defers the Search data reader grant."
  type        = string
  default     = ""
  validation {
    condition     = var.agent_principal_id == "" || can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", var.agent_principal_id))
    error_message = "Supply the hosted agent's principal UUID."
  }
}

variable "enable_monitoring" {
  type    = bool
  default = true
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "enable_avm_telemetry" {
  type        = bool
  description = "Allow the published workload modules to emit AVM usage telemetry."
  default     = false
}
